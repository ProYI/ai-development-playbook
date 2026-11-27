#!/usr/bin/env bash
#
# run-tests.sh — Batch 3 脚本测试（init / check / sync / 依赖检查）
#
# 用法:
#   bash scripts/tests/run-tests.sh
#
# 环境变量:
#   TEST_ROOT_BASE   测试根目录的父目录（默认使用 mktemp 生成的临时目录）。
#                    Git Bash/MSYS 下原生 git 会把 /tmp 解析成 <当前盘>:/tmp，
#                    建议显式指定 Windows 风格路径，例如 TEST_ROOT_BASE=D:/tmp
#   TEST_KEEP=1      测试结束后保留临时目录（排查失败用）
#
# 说明:
#   - 只使用临时目录与临时 bare 远端，不触碰任何真实业务仓库。
#   - 依赖: bash、git、yq v4（yq 必须在 PATH 中；D2/D3 用例会临时遮蔽它）。
#
set -u -o pipefail

HERE=$(cd "$(dirname "$0")" && pwd -P)
SCRIPTS_DIR=$(cd "$HERE/.." && pwd -P)
INIT="$SCRIPTS_DIR/init-workspace.sh"
CHECK="$SCRIPTS_DIR/workspace-check.sh"
SYNC="$SCRIPTS_DIR/workspace-sync.sh"

if [ -n "${TEST_ROOT_BASE:-}" ]; then
  mkdir -p "$TEST_ROOT_BASE"
  WORK=$(mktemp -d "$TEST_ROOT_BASE/pbtest.XXXXXX")
else
  WORK=$(mktemp -d "${TMPDIR:-/tmp}/pbtest.XXXXXX")
fi
WORK=$(cd "$WORK" && pwd -P)
# Git Bash/MSYS 下 pwd 返回 /d/x 而原生 git 需要 D:/x，统一为混合路径
if command -v cygpath >/dev/null 2>&1; then
  WORK=$(cygpath -m "$WORK")
fi
LOGDIR="$WORK/logs"
mkdir -p "$LOGDIR" "$WORK/remotes" "$WORK/seeds"

GIT_ID=(-c user.email=test@example.com -c user.name=tester)

TOTAL=0; PASSED=0; FAILED=0; NOTRUN=0
RESULTS=()

record() { # id desc status [note]
  local id="$1" desc="$2" status="$3" note="${4:-}"
  TOTAL=$((TOTAL + 1))
  case "$status" in
    PASS) PASSED=$((PASSED + 1)) ;;
    FAIL) FAILED=$((FAILED + 1)) ;;
    *) NOTRUN=$((NOTRUN + 1)) ;;
  esac
  RESULTS+=("$id|$desc|$status|$note")
  printf '%-5s %-56s %-6s %s\n' "$id" "$desc" "$status" "$note"
}

# 创建一个带初始提交的 bare 远端，返回其路径
make_remote() { # $1 = 名称（可含 /）
  local name="$1"
  local bare="$WORK/remotes/$name.git"
  local seed="$WORK/seeds/$name"
  mkdir -p "$(dirname "$bare")" "$(dirname "$seed")"
  git init --bare -q -b main "$bare"
  git init -q -b main "$seed"
  (
    cd "$seed" || exit 1
    echo "seed $name" > README.md
    git add README.md
    git "${GIT_ID[@]}" commit -qm "init $name"
    git remote add origin "$bare"
    git push -q -u origin main
  ) >/dev/null 2>&1
  printf '%s' "$bare"
}

# 在 seed 仓库新增提交并推送（使所有克隆端落后）
push_remote_commit() { # $1 = 名称, $2 = 文件内容
  local seed="$WORK/seeds/$1"
  (
    cd "$seed" || exit 1
    echo "$2" >> README.md
    git add README.md
    git "${GIT_ID[@]}" commit -qm "$2"
    git push -q origin main
  ) >/dev/null 2>&1
}

# 创建 workspace + yaml；参数为 "name:relpath" 列表
setup_ws() { # $1 = case id, 其余 = specs
  local case_id="$1"; shift
  local dir="$WORK/$case_id"
  mkdir -p "$dir/ws"
  WS="$dir/ws"
  local yaml spec name rel url
  yaml=$'product:\n  name: test-product\n  docs_repo: product-docs\nrepositories:\n'
  for spec in "$@"; do
    name="${spec%%:*}"
    rel="${spec#*:}"
    url=$(make_remote "$case_id/$name")
    yaml+="  - name: $name"$'\n'"    url: $url"$'\n'"    path: $rel"$'\n'
  done
  yaml+=$'defaults:\n  main_branch: main\n'
  printf '%s' "$yaml" > "$WS/workspace.yaml"
  CASE_ID="$case_id"
}

run() { # run <logname> <script> [args...] -> 设置 RC
  local log="$LOGDIR/$1.log"; shift
  "$@" > "$log" 2>&1
  RC=$?
}

log_has() { # $1 logname, $2 pattern
  grep -qF -- "$2" "$LOGDIR/$1.log" 2>/dev/null
}

repo_path() { # $1 = relpath
  printf '%s/%s' "$WS" "$1"
}

expect() { # $1 id $2 desc $3 expected_rc $4 logname $5 pattern(optional)
  local id="$1" desc="$2" want="$3" log="$4" pat="${5:-}"
  if [ "$RC" -ne "$want" ]; then
    record "$id" "$desc" FAIL "exit=$RC (want $want); log=$log.log"
    return 1
  fi
  if [ -n "$pat" ] && ! log_has "$log" "$pat"; then
    record "$id" "$desc" FAIL "missing '$pat'; log=$log.log"
    return 1
  fi
  record "$id" "$desc" PASS
  return 0
}

echo "== Batch 3 script tests =="
echo "   work dir: $WORK"
echo "   scripts : $SCRIPTS_DIR"
echo

if ! command -v yq >/dev/null 2>&1; then
  echo "!! yq not found in PATH. Most cases will be skipped (NOT RUN)." >&2
  echo "!! Install yq v4 and re-run, e.g. PATH=/path/to/yq-dir:\$PATH" >&2
fi

##############################################################################
# 依赖检查
##############################################################################

# D1: yq v4 正常
setup_ws D1 "product-docs:product-docs"
run d1-init "$INIT" "$WS"
run d1 "$CHECK" "$WS"
if expect D1 "依赖: yq v4 正常（check 输出 yq v4.x）" 0 d1 "yq v4."; then :; fi

# D2: yq 不存在 -> 明确报错、非零
BASH_BIN=$(command -v bash)
D2BIN="$WORK/d2-bin"
mkdir -p "$D2BIN"
run d2 env PATH="$D2BIN" "$BASH_BIN" "$INIT" "$WS"
if expect D2 "依赖: yq 不存在时明确报错并返回非零" 2 d2 "未找到 yq"; then :; fi

# D3: yq 版本不符 -> 明确报错、非零
D3BIN="$WORK/d3-bin"
mkdir -p "$D3BIN"
printf '#!/usr/bin/env bash\necho "yq 3.4.1"\nexit 0\n' > "$D3BIN/yq"
chmod +x "$D3BIN/yq"
# MSYS 下 PATH 中的脚本需以 POSIX 形式路径加入才能被解析（D:/x -> /d/x）
D3PATH="$D3BIN"
if command -v cygpath >/dev/null 2>&1; then
  D3PATH=$(cygpath -u "$D3BIN")
fi
run d3 env PATH="$D3PATH:$PATH" "$BASH_BIN" "$INIT" "$WS"
if expect D3 "依赖: yq 版本不符时明确报错并返回非零" 2 d3 "版本不满足要求"; then :; fi

##############################################################################
# init-workspace
##############################################################################

# I1: 全新 Workspace 单仓库初始化
setup_ws I1 "product-docs:my-product/product-docs"
run i1 "$INIT" "$WS"
if expect I1 "init: 全新 Workspace 成功克隆单个仓库" 0 i1 "1 cloned, 0 skipped, 0 failed"; then
  [ -d "$(repo_path my-product/product-docs)/.git" ] || record I1-check "init: 克隆目录存在且为 Git 仓库" FAIL
fi

# I2: 多仓库初始化
setup_ws I2 "product-docs:my-product/product-docs" "backend-user:my-product/backend-user" "frontend-web:my-product/frontend-web"
run i2 "$INIT" "$WS"
if expect I2 "init: 多仓库全部克隆成功" 0 i2 "3 cloned, 0 skipped, 0 failed"; then :; fi

# I3: 重复执行不覆盖（幂等）
run i3a "$INIT" "$WS"
head_before=$(git -C "$(repo_path my-product/backend-user)" rev-parse HEAD)
echo "local change" > "$(repo_path my-product/backend-user)/local.txt"
run i3b "$INIT" "$WS"
head_after=$(git -C "$(repo_path my-product/backend-user)" rev-parse HEAD)
if expect I3 "init: 重复执行识别已存在仓库并跳过" 0 i3b "0 cloned, 3 skipped, 0 failed"; then
  if [ "$head_before" = "$head_after" ] && [ -f "$(repo_path my-product/backend-user)/local.txt" ]; then
    record I3b "init: 重复执行不修改已有仓库（HEAD/工作区保留）" PASS
  else
    record I3b "init: 重复执行不修改已有仓库（HEAD/工作区保留）" FAIL "HEAD or worktree changed"
  fi
fi

# I5: 目标路径存在但不是 Git 仓库
setup_ws I5 "product-docs:my-product/product-docs"
mkdir -p "$(repo_path my-product/product-docs)"
echo "keep me" > "$(repo_path my-product/product-docs)/existing.txt"
run i5 "$INIT" "$WS"
if expect I5 "init: 已存在但非 Git 仓库时报错且不删除目录" 1 i5 "不是 Git 仓库"; then
  if [ -f "$(repo_path my-product/product-docs)/existing.txt" ]; then
    record I5b "init: 非 Git 目录内容未被删除" PASS
  else
    record I5b "init: 非 Git 目录内容未被删除" FAIL "file removed"
  fi
fi

# I6: 单仓库克隆失败 -> 非零，成功仓库保留
setup_ws I6 "product-docs:my-product/product-docs" "backend-user:my-product/backend-user"
yq -i ".repositories[1].url = \"$WORK/nonexistent/backend-user.git\"" "$WS/workspace.yaml"
run i6 "$INIT" "$WS"
if expect I6 "init: 单仓库克隆失败返回非零且保留已成功仓库" 1 i6 "clone 失败"; then
  if [ -d "$(repo_path my-product/product-docs)/.git" ] && [ ! -d "$(repo_path my-product/backend-user)" ]; then
    record I6b "init: 失败仓库未创建、成功仓库保留" PASS
  else
    record I6b "init: 失败仓库未创建、成功仓库保留" FAIL
  fi
fi

# I7: 修复配置后重跑可继续
yq -i ".repositories[1].url = \"$WORK/remotes/I6/backend-user.git\"" "$WS/workspace.yaml"
run i7 "$INIT" "$WS"
if expect I7 "init: 修复配置后重跑可继续（只补缺失仓库）" 0 i7 "1 cloned, 1 skipped, 0 failed"; then :; fi

# I8: 路径包含空格
setup_ws I8 "product-docs:my product/product docs" "backend-user:my product/back end user"
run i8 "$INIT" "$WS"
if expect I8 "init: 支持包含空格的仓库路径" 0 i8 "2 cloned, 0 skipped, 0 failed"; then
  if [ -d "$(repo_path "my product/back end user")/.git" ]; then
    record I8b "init: 空格路径目录已正确克隆" PASS
  else
    record I8b "init: 空格路径目录已正确克隆" FAIL
  fi
fi

# --- 符号链接越界（P1）--------------------------------------------------
# Windows/Git Bash 下若无法创建真实符号链接，相关用例标记 NOT RUN 而非 FAIL。
mk_symlink() { # $1 = link path, $2 = target
  ln -s "$2" "$1" 2>/dev/null || true
  [ -L "$1" ]
}

# I9: 目标路径本身是指向 Workspace 外部的符号链接
setup_ws I9 "product-docs:linked/product-docs"
mkdir -p "$WORK/I9/outside/product-docs"
if mk_symlink "$WS/linked" "$WORK/I9/outside"; then
  run i9 "$INIT" "$WS"
  if expect I9 "init: 目标路径为外部符号链接时停止" 1 i9 "越界"; then
    if [ -d "$WORK/I9/outside/product-docs/.git" ]; then
      record I9b "init: 未通过外部符号链接在 Workspace 外创建仓库" FAIL "cloned outside"
    elif [ -L "$WS/linked" ]; then
      record I9b "init: 未通过外部符号链接在 Workspace 外创建仓库" PASS
    else
      record I9b "init: 未通过外部符号链接在 Workspace 外创建仓库" FAIL "symlink removed"
    fi
  fi
else
  record I9 "init: 目标路径为外部符号链接时停止" "NOT RUN" "cannot create symlink"
  record I9b "init: 未通过外部符号链接在 Workspace 外创建仓库" "NOT RUN" "cannot create symlink"
fi

# I10: 目标路径的父目录是指向 Workspace 外部的符号链接
setup_ws I10 "product-docs:linkparent/product-docs"
mkdir -p "$WORK/I10/outside"
if mk_symlink "$WS/linkparent" "$WORK/I10/outside"; then
  run i10 "$INIT" "$WS"
  if expect I10 "init: 父目录为外部符号链接时停止" 1 i10 "越界"; then
    if [ -e "$WORK/I10/outside/product-docs" ]; then
      record I10b "init: 未在外部父目录下创建仓库" FAIL "created outside"
    elif [ -L "$WS/linkparent" ]; then
      record I10b "init: 未在外部父目录下创建仓库" PASS
    else
      record I10b "init: 未在外部父目录下创建仓库" FAIL "symlink removed"
    fi
  fi
else
  record I10 "init: 父目录为外部符号链接时停止" "NOT RUN" "cannot create symlink"
  record I10b "init: 未在外部父目录下创建仓库" "NOT RUN" "cannot create symlink"
fi

# I11: 符号链接指向 Workspace 内部时允许（不误伤合法场景）
setup_ws I11 "product-docs:alias/product-docs"
mkdir -p "$WS/real"
if mk_symlink "$WS/alias" "$WS/real"; then
  run i11 "$INIT" "$WS"
  if expect I11 "init: 指向 Workspace 内部的符号链接仍可克隆" 0 i11 "1 cloned, 0 skipped, 0 failed"; then
    if [ -d "$WS/real/product-docs/.git" ]; then
      record I11b "init: 内部符号链接克隆落在 Workspace 内" PASS
    else
      record I11b "init: 内部符号链接克隆落在 Workspace 内" FAIL
    fi
  fi
else
  record I11 "init: 指向 Workspace 内部的符号链接仍可克隆" "NOT RUN" "cannot create symlink"
  record I11b "init: 内部符号链接克隆落在 Workspace 内" "NOT RUN" "cannot create symlink"
fi

# I12: 边界检查不误伤普通相对路径
setup_ws I12 "product-docs:plain/dir/product-docs"
run i12 "$INIT" "$WS"
if expect I12 "init: 普通相对路径未被边界检查误伤" 0 i12 "1 cloned, 0 skipped, 0 failed"; then
  if [ -d "$(repo_path plain/dir/product-docs)/.git" ]; then
    record I12b "init: 普通相对路径克隆位置正确" PASS
  else
    record I12b "init: 普通相对路径克隆位置正确" FAIL
  fi
fi

##############################################################################
# workspace-check
##############################################################################

# C1: 全部正常
setup_ws C1 "product-docs:my-product/product-docs" "backend-user:my-product/backend-user"
run c1-init "$INIT" "$WS"
run c1 "$CHECK" "$WS"
if expect C1 "check: 全部仓库正常时退出码 0" 0 c1 "2 ok, 0 warning, 0 failed"; then :; fi

# C2: 未暂存修改
setup_ws C2 "product-docs:my-product/product-docs"
run c2-init "$INIT" "$WS"
echo "dirty" >> "$(repo_path my-product/product-docs)/README.md"
run c2 "$CHECK" "$WS"
if expect C2 "check: 识别未暂存修改" 1 c2 "unstaged=1"; then :; fi

# C3: 已暂存修改
setup_ws C3 "product-docs:my-product/product-docs"
run c3-init "$INIT" "$WS"
echo "staged" >> "$(repo_path my-product/product-docs)/README.md"
git -C "$(repo_path my-product/product-docs)" add README.md
run c3 "$CHECK" "$WS"
if expect C3 "check: 识别已暂存修改" 1 c3 "staged=1"; then :; fi

# C4: 未跟踪文件
setup_ws C4 "product-docs:my-product/product-docs"
run c4-init "$INIT" "$WS"
echo "untracked" > "$(repo_path my-product/product-docs)/new-file.txt"
run c4 "$CHECK" "$WS"
if expect C4 "check: 识别未跟踪文件" 1 c4 "untracked=1"; then :; fi

# C5: 本地未推送提交
setup_ws C5 "product-docs:my-product/product-docs"
run c5-init "$INIT" "$WS"
(
  cd "$(repo_path my-product/product-docs)" || exit 1
  echo "local" >> README.md
  git add README.md
  git "${GIT_ID[@]}" commit -qm "local-only commit"
)
run c5 "$CHECK" "$WS"
if expect C5 "check: 识别本地未推送提交并列出提交" 1 c5 "local-only commit"; then :; fi

# C6: 本地落后远端
setup_ws C6 "product-docs:my-product/product-docs"
run c6-init "$INIT" "$WS"
push_remote_commit C6/product-docs "remote-update"
run c6 "$CHECK" "$WS"
if expect C6 "check: 识别本地落后远端" 1 c6 "behind: 1"; then :; fi

# C7: 本地与远端分叉
setup_ws C7 "product-docs:my-product/product-docs"
run c7-init "$INIT" "$WS"
push_remote_commit C7/product-docs "remote-side"
(
  cd "$(repo_path my-product/product-docs)" || exit 1
  echo "local-side" >> README.md
  git add README.md
  git "${GIT_ID[@]}" commit -qm "local-side"
)
run c7 "$CHECK" "$WS"
if expect C7 "check: 识别本地与远端分叉" 1 c7 "diverged: yes"; then :; fi

# C8: 没有 upstream
setup_ws C8 "product-docs:my-product/product-docs"
run c8-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" branch --unset-upstream
run c8 "$CHECK" "$WS"
if expect C8 "check: 没有 upstream 时明确报告" 1 c8 "upstream: (none)"; then :; fi

# C9: detached HEAD
setup_ws C9 "product-docs:my-product/product-docs"
run c9-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" checkout -q --detach HEAD
run c9 "$CHECK" "$WS"
if expect C9 "check: 识别 detached HEAD" 1 c9 "detached: yes"; then :; fi

# C10: fetch 失败
setup_ws C10 "product-docs:my-product/product-docs"
run c10-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" remote set-url origin "$WORK/nonexistent-remote.git"
run c10 "$CHECK" "$WS"
if expect C10 "check: fetch 失败时标记远端状态未知" 2 c10 "fetch 失败"; then :; fi

# C11: 多仓库中单个异常仍输出其他仓库
setup_ws C11 "product-docs:my-product/product-docs" "backend-user:my-product/backend-user"
run c11-init "$INIT" "$WS"
git -C "$(repo_path my-product/backend-user)" remote set-url origin "$WORK/nonexistent-remote.git"
run c11 "$CHECK" "$WS"
if expect C11 "check: 单仓库异常不影响其他仓库检查" 2 c11 "product-docs"; then
  if log_has c11 "backend-user" && log_has c11 "fetch 失败"; then
    record C11b "check: 异常仓库与正常仓库结果同时输出" PASS
  else
    record C11b "check: 异常仓库与正常仓库结果同时输出" FAIL
  fi
fi

# C12: 检查过程不改变仓库状态
setup_ws C12 "product-docs:my-product/product-docs"
run c12-init "$INIT" "$WS"
repo=$(repo_path my-product/product-docs)
before_head=$(git -C "$repo" rev-parse HEAD)
before_ref=$(git -C "$repo" symbolic-ref HEAD)
before_status=$(git -C "$repo" status --porcelain)
before_count=$(git -C "$repo" rev-list --count HEAD)
run c12 "$CHECK" "$WS"
after_head=$(git -C "$repo" rev-parse HEAD)
after_ref=$(git -C "$repo" symbolic-ref HEAD)
after_status=$(git -C "$repo" status --porcelain)
after_count=$(git -C "$repo" rev-list --count HEAD)
if [ "$before_head" = "$after_head" ] && [ "$before_ref" = "$after_ref" ] \
   && [ "$before_status" = "$after_status" ] && [ "$before_count" = "$after_count" ]; then
  record C12 "check: 检查未修改工作区/分支/提交历史" PASS
else
  record C12 "check: 检查未修改工作区/分支/提交历史" FAIL "state changed"
fi

# C13: 列出修改文件明细（分类 + 含空格文件名）
setup_ws C13 "product-docs:my-product/product-docs"
run c13-init "$INIT" "$WS"
c13repo=$(repo_path my-product/product-docs)
echo "edit" >> "$c13repo/README.md"
echo "s" > "$c13repo/staged file.txt"
git -C "$c13repo" add "staged file.txt"
echo "u" > "$c13repo/untracked file.txt"
run c13 "$CHECK" "$WS"
if expect C13 "check: 按 staged/unstaged/untracked 列出修改文件" 1 c13 "staged (1):"; then
  if log_has c13 "staged file.txt" && log_has c13 "untracked file.txt" \
     && log_has c13 "unstaged (1):" && log_has c13 "README.md"; then
    record C13b "check: 含空格文件名完整显示且未错分" PASS
  else
    record C13b "check: 含空格文件名完整显示且未错分" FAIL "missing entry"
  fi
fi

# C14: 重命名显示源路径与目标路径
setup_ws C14 "product-docs:my-product/product-docs"
run c14-init "$INIT" "$WS"
c14repo=$(repo_path my-product/product-docs)
git -C "$c14repo" mv README.md "renamed readme.md"
run c14 "$CHECK" "$WS"
if expect C14 "check: 重命名显示为 旧路径 -> 新路径" 1 c14 "README.md -> renamed readme.md"; then :; fi

##############################################################################
# workspace-sync
##############################################################################

# S1: 已是最新 -> 跳过
setup_ws S1 "product-docs:my-product/product-docs"
run s1-init "$INIT" "$WS"
run s1 "$SYNC" "$WS"
if expect S1 "sync: 本地与远端一致时跳过" 0 s1 "SKIPPED"; then :; fi

# S2: 落后且干净 -> fast-forward 成功
setup_ws S2 "product-docs:my-product/product-docs"
run s2-init "$INIT" "$WS"
push_remote_commit S2/product-docs "remote-ff"
remote_sha=$(git -C "$WORK/remotes/S2/product-docs.git" rev-parse main)
run s2 "$SYNC" "$WS"
if expect S2 "sync: 落后且干净时 fast-forward 成功" 0 s2 "SYNCED"; then
  local_sha=$(git -C "$(repo_path my-product/product-docs)" rev-parse HEAD)
  if [ "$local_sha" = "$remote_sha" ]; then
    record S2b "sync: fast-forward 后本地 HEAD 等于远端" PASS
  else
    record S2b "sync: fast-forward 后本地 HEAD 等于远端" FAIL "$local_sha != $remote_sha"
  fi
fi

# S3: 未提交修改 -> 停止且保留修改
setup_ws S3 "product-docs:my-product/product-docs"
run s3-init "$INIT" "$WS"
push_remote_commit S3/product-docs "remote-s3"
echo "my local edit" >> "$(repo_path my-product/product-docs)/README.md"
run s3 "$SYNC" "$WS"
if expect S3 "sync: 存在未提交修改时停止" 1 s3 "STOPPED"; then
  if grep -q "my local edit" "$(repo_path my-product/product-docs)/README.md"; then
    record S3b "sync: 停止后本地修改完整保留" PASS
  else
    record S3b "sync: 停止后本地修改完整保留" FAIL
  fi
fi

# S4: 未跟踪文件 -> 停止
setup_ws S4 "product-docs:my-product/product-docs"
run s4-init "$INIT" "$WS"
push_remote_commit S4/product-docs "remote-s4"
echo "untracked" > "$(repo_path my-product/product-docs)/notes.txt"
run s4 "$SYNC" "$WS"
if expect S4 "sync: 存在未跟踪文件时停止" 1 s4 "untracked=1"; then :; fi

# S5: 已暂存修改 -> 停止
setup_ws S5 "product-docs:my-product/product-docs"
run s5-init "$INIT" "$WS"
push_remote_commit S5/product-docs "remote-s5"
echo "staged edit" >> "$(repo_path my-product/product-docs)/README.md"
git -C "$(repo_path my-product/product-docs)" add README.md
run s5 "$SYNC" "$WS"
if expect S5 "sync: 存在已暂存修改时停止" 1 s5 "staged=1"; then :; fi

# S6: 本地领先 -> 停止（不推送）
setup_ws S6 "product-docs:my-product/product-docs"
run s6-init "$INIT" "$WS"
(
  cd "$(repo_path my-product/product-docs)" || exit 1
  echo "ahead" >> README.md
  git add README.md
  git "${GIT_ID[@]}" commit -qm "ahead-commit"
)
remote_before=$(git -C "$WORK/remotes/S6/product-docs.git" rev-parse main)
run s6 "$SYNC" "$WS"
if expect S6 "sync: 本地领先远端时停止且不推送" 1 s6 "领先远端"; then
  remote_after=$(git -C "$WORK/remotes/S6/product-docs.git" rev-parse main)
  if [ "$remote_before" = "$remote_after" ]; then
    record S6b "sync: 未对远端执行任何推送" PASS
  else
    record S6b "sync: 未对远端执行任何推送" FAIL "remote changed"
  fi
fi

# S7: 分叉 -> 停止
setup_ws S7 "product-docs:my-product/product-docs"
run s7-init "$INIT" "$WS"
push_remote_commit S7/product-docs "remote-div"
(
  cd "$(repo_path my-product/product-docs)" || exit 1
  echo "local-div" >> README.md
  git add README.md
  git "${GIT_ID[@]}" commit -qm "local-div"
)
run s7 "$SYNC" "$WS"
if expect S7 "sync: 本地与远端分叉时停止" 1 s7 "分叉"; then :; fi

# S8: 无 upstream -> 停止
setup_ws S8 "product-docs:my-product/product-docs"
run s8-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" branch --unset-upstream
run s8 "$SYNC" "$WS"
if expect S8 "sync: 没有 upstream 时停止" 1 s8 "没有 upstream"; then :; fi

# S9: detached HEAD -> 停止
setup_ws S9 "product-docs:my-product/product-docs"
run s9-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" checkout -q --detach HEAD
run s9 "$SYNC" "$WS"
if expect S9 "sync: detached HEAD 时停止" 1 s9 "detached HEAD"; then :; fi

# S10: fetch 失败 -> 停止
setup_ws S10 "product-docs:my-product/product-docs"
run s10-init "$INIT" "$WS"
git -C "$(repo_path my-product/product-docs)" remote set-url origin "$WORK/nonexistent-remote.git"
run s10 "$SYNC" "$WS"
if expect S10 "sync: fetch 失败时停止" 1 s10 "fetch 失败"; then :; fi

# S11: 多仓库部分成功、部分停止
setup_ws S11 "product-docs:my-product/product-docs" "backend-user:my-product/backend-user"
run s11-init "$INIT" "$WS"
push_remote_commit S11/product-docs "remote-s11"
echo "dirty" >> "$(repo_path my-product/backend-user)/README.md"
run s11 "$SYNC" "$WS"
if expect S11 "sync: 多仓库部分同步、部分停止时结果准确" 1 s11 "1 synced, 0 skipped, 1 stopped"; then
  backend_head=$(git -C "$(repo_path my-product/backend-user)" rev-parse HEAD)
  remote_backend=$(git -C "$WORK/remotes/S11/backend-user.git" rev-parse main)
  if [ "$backend_head" = "$remote_backend" ]; then
    record S11b "sync: 被停止的仓库未被改动" PASS
  else
    record S11b "sync: 被停止的仓库未被改动" FAIL
  fi
fi

# S12: 无法计算 ahead/behind 时必须 STOPPED（P0：绝不 SKIPPED、绝不 pull）
setup_ws S12 "product-docs:my-product/product-docs"
run s12-init "$INIT" "$WS"
s12repo=$(repo_path my-product/product-docs)
# 构造：upstream 有效、远端可达、但本地 HEAD 指向不存在的分支（unborn），rev-list 必然失败
git -C "$s12repo" symbolic-ref HEAD refs/heads/orphan-unborn
git -C "$s12repo" config branch.orphan-unborn.remote origin
git -C "$s12repo" config branch.orphan-unborn.merge refs/heads/main
remote_before_s12=$(git -C "$WORK/remotes/S12/product-docs.git" rev-parse main)
run s12 "$SYNC" "$WS"
if expect S12 "sync: 无法计算 ahead/behind 时停止（不得跳过）" 1 s12 "STOPPED"; then
  if log_has s12 "SKIPPED"; then
    record S12b "sync: 比较失败时未误报 SKIPPED" FAIL "log contains SKIPPED"
  elif log_has s12 "SYNCED"; then
    record S12b "sync: 比较失败时未误报 SKIPPED" FAIL "log contains SYNCED"
  else
    record S12b "sync: 比较失败时未误报 SKIPPED" PASS
  fi
fi
# S12c: 未执行任何拉取/推送，HEAD 与远端均未变
s12_head=$(git -C "$s12repo" symbolic-ref HEAD 2>/dev/null)
remote_after_s12=$(git -C "$WORK/remotes/S12/product-docs.git" rev-parse main)
if [ "$s12_head" = "refs/heads/orphan-unborn" ] && [ "$remote_before_s12" = "$remote_after_s12" ] \
   && ! git -C "$s12repo" rev-parse --verify -q refs/heads/orphan-unborn >/dev/null 2>&1; then
  record S12c "sync: 比较失败时未执行 pull，HEAD 与远端保持原状" PASS
else
  record S12c "sync: 比较失败时未执行 pull，HEAD 与远端保持原状" FAIL "state changed"
fi

##############################################################################
# 配置校验（明显非法配置必须在克隆前报错，退出码 2）
##############################################################################

# 仅创建 workspace.yaml，不创建远端
mk_raw_ws() { # $1 = case id
  local dir="$WORK/$1"
  mkdir -p "$dir/ws"
  WS="$dir/ws"
}

# V1: 缺少 product.name
mk_raw_ws V1
cat > "$WS/workspace.yaml" <<'YAML'
product:
  docs_repo: product-docs
repositories:
  - name: product-docs
    url: https://example.invalid/docs.git
    path: my-product/product-docs
YAML
run v1 "$INIT" "$WS"
if expect V1 "config: 缺少 product.name 时提前报错" 2 v1 "缺少 product.name"; then :; fi

# V2: repositories 为空数组
mk_raw_ws V2
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: product-docs
repositories: []
YAML
run v2 "$INIT" "$WS"
if expect V2 "config: repositories 为空时提前报错" 2 v2 "不能为空"; then :; fi

# V3: 仓库名重复
mk_raw_ws V3
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: product-docs
repositories:
  - name: product-docs
    url: https://example.invalid/a.git
    path: a
  - name: product-docs
    url: https://example.invalid/b.git
    path: b
YAML
run v3 "$INIT" "$WS"
if expect V3 "config: 仓库名重复时提前报错" 2 v3 "仓库名重复"; then :; fi

# V4: docs_repo 未出现在 repositories 中
mk_raw_ws V4
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: missing-docs
repositories:
  - name: product-docs
    url: https://example.invalid/a.git
    path: a
YAML
run v4 "$INIT" "$WS"
if expect V4 "config: docs_repo 不存在时提前报错" 2 v4 "未出现在 repositories 中"; then :; fi

# V5: path 为绝对路径
mk_raw_ws V5
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: product-docs
repositories:
  - name: product-docs
    url: https://example.invalid/a.git
    path: /abs/path
YAML
run v5 "$INIT" "$WS"
if expect V5 "config: path 为绝对路径时提前报错" 2 v5 "不能是绝对路径"; then :; fi

# V6: path 含 ..
mk_raw_ws V6
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: product-docs
repositories:
  - name: product-docs
    url: https://example.invalid/a.git
    path: a/../../outside
YAML
run v6 "$INIT" "$WS"
if expect V6 "config: path 含 '..' 时提前报错" 2 v6 "不得包含 '..'"; then :; fi

# V7: 非法 YAML
mk_raw_ws V7
printf 'product: [unclosed\nrepositories: oops\n' > "$WS/workspace.yaml"
run v7 "$INIT" "$WS"
if expect V7 "config: 非法 YAML 时提前报错" 2 v7 "不是合法 YAML"; then :; fi

# V8: repositories 不是数组
mk_raw_ws V8
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: product-docs
repositories:
  product-docs:
    url: https://example.invalid/a.git
YAML
run v8 "$INIT" "$WS"
if expect V8 "config: repositories 不是数组时提前报错" 2 v8 "必须是数组"; then :; fi

# V9: 非法配置不得产生任何克隆目录
if [ -d "$WORK/V1/ws/my-product" ]; then
  record V9 "config: 校验失败时未执行任何克隆" FAIL "unexpected dir"
else
  record V9 "config: 校验失败时未执行任何克隆" PASS
fi

##############################################################################
# 路径规范化与冲突检查（P 组）
# 覆盖：规范化别名、规范化后重复、父子嵌套（双向）、合法相邻、含空格、非法路径
##############################################################################

# P1: foo 与 ./foo 规范化后重复
mk_raw_ws P1
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo
  - name: b
    url: https://example.invalid/b.git
    path: ./foo
YAML
run p1 "$INIT" "$WS"
if expect P1 "path: foo 与 ./foo 规范化后重复时拒绝" 2 p1 "规范化后重复"; then :; fi

# P2: foo/ 与 foo 规范化后重复
mk_raw_ws P2
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo/
  - name: b
    url: https://example.invalid/b.git
    path: foo
YAML
run p2 "$INIT" "$WS"
if expect P2 "path: foo/ 与 foo 规范化后重复时拒绝" 2 p2 "规范化后重复"; then :; fi

# P3: foo 与 foo/bar 父子嵌套
mk_raw_ws P3
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo
  - name: b
    url: https://example.invalid/b.git
    path: foo/bar
YAML
run p3 "$INIT" "$WS"
if expect P3 "path: foo 与 foo/bar 父子嵌套时拒绝" 2 p3 "父子嵌套"; then :; fi

# P4: foo/bar 与 foo 反向配置顺序也必须拒绝
mk_raw_ws P4
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo/bar
  - name: b
    url: https://example.invalid/b.git
    path: foo
YAML
run p4 "$INIT" "$WS"
if expect P4 "path: foo/bar 与 foo 反向顺序也拒绝" 2 p4 "父子嵌套"; then :; fi

# P5: foo 与 foobar 合法（不得误判为父子）
setup_ws P5 "product-docs:foo" "backend:foobar"
run p5 "$INIT" "$WS"
if expect P5 "path: foo 与 foobar 属合法相邻，正常克隆" 0 p5 "2 cloned, 0 skipped, 0 failed"; then
  if [ -d "$(repo_path foo)/.git" ] && [ -d "$(repo_path foobar)/.git" ]; then
    record P5b "path: foo 与 foobar 目录各自独立创建" PASS
  else
    record P5b "path: foo 与 foobar 目录各自独立创建" FAIL
  fi
fi

# P6: 别名路径 + 含空格，规范化后正常克隆
setup_ws P6 "product-docs:my dir//sub/./repo/"
run p6 "$INIT" "$WS"
if expect P6 "path: 别名与空格组合路径可正常初始化" 0 p6 "1 cloned, 0 skipped, 0 failed"; then
  if [ -d "$WS/my dir/sub/repo/.git" ]; then
    record P6b "path: 别名路径实际落地为规范化后的目录" PASS
  else
    record P6b "path: 别名路径实际落地为规范化后的目录" FAIL "unexpected dir"
  fi
fi

# P7: path 为 "." 时拒绝
mk_raw_ws P7
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: .
YAML
run p7 "$INIT" "$WS"
if expect P7 "path: '.' 规范化后为空时拒绝" 2 p7 "规范化后为空"; then :; fi

# P8: workspace-check 同样拒绝规范化后重复
mk_raw_ws P8
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo//bar
  - name: b
    url: https://example.invalid/b.git
    path: foo/bar
YAML
run p8 "$CHECK" "$WS"
if expect P8 "check: 同样拒绝规范化后重复的路径" 2 p8 "规范化后重复"; then :; fi

# P9: workspace-sync 同样拒绝父子嵌套
mk_raw_ws P9
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: svc
  - name: b
    url: https://example.invalid/b.git
    path: svc/api
YAML
run p9 "$SYNC" "$WS"
if expect P9 "sync: 同样拒绝父子嵌套的路径" 2 p9 "父子嵌套"; then :; fi

# P10: 非法路径配置不得创建任何目录
p10_bad=""
for d in "$WORK/P1/ws/foo" "$WORK/P2/ws/foo" "$WORK/P3/ws/foo" \
         "$WORK/P4/ws/foo" "$WORK/P7/ws/foo"; do
  [ -e "$d" ] && p10_bad="$p10_bad $d"
done
[ -e "$WORK/P7/ws/.git" ] && p10_bad="$p10_bad $WORK/P7/ws/.git"
if [ -z "$p10_bad" ]; then
  record P10 "path: 配置非法时未创建任何仓库目录" PASS
else
  record P10 "path: 配置非法时未创建任何仓库目录" FAIL "created:$p10_bad"
fi

# P11: 反斜杠路径直接拒绝（init）
mk_raw_ws P11
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: 'foo\bar'
YAML
run p11 "$INIT" "$WS"
if expect P11 "path: 含反斜杠时拒绝（init）" 2 p11 "不得包含反斜杠"; then :; fi

# P12: 正斜杠对照组，正常通过
setup_ws P12 "product-docs:foo/bar"
run p12 "$INIT" "$WS"
if expect P12 "path: 正斜杠路径正常通过（对照组）" 0 p12 "1 cloned, 0 skipped, 0 failed"; then
  if [ -d "$(repo_path foo/bar)/.git" ]; then
    record P12b "path: 正斜杠路径克隆位置正确" PASS
  else
    record P12b "path: 正斜杠路径克隆位置正确" FAIL
  fi
fi

# P13: 反斜杠与正斜杠混用时整体拒绝，不会被当成两个独立合法路径
mk_raw_ws P13
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: foo/bar
  - name: b
    url: https://example.invalid/b.git
    path: 'foo\bar'
YAML
run p13 "$INIT" "$WS"
if expect P13 "path: 反斜杠与正斜杠混用时整体拒绝" 2 p13 "不得包含反斜杠"; then :; fi

# P14: workspace-check 同样拒绝反斜杠
mk_raw_ws P14
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: 'svc\api'
YAML
run p14 "$CHECK" "$WS"
if expect P14 "check: 同样拒绝反斜杠路径" 2 p14 "不得包含反斜杠"; then :; fi

# P15: workspace-sync 同样拒绝反斜杠
mk_raw_ws P15
cat > "$WS/workspace.yaml" <<'YAML'
product:
  name: p
  docs_repo: a
repositories:
  - name: a
    url: https://example.invalid/a.git
    path: 'svc\api'
YAML
run p15 "$SYNC" "$WS"
if expect P15 "sync: 同样拒绝反斜杠路径" 2 p15 "不得包含反斜杠"; then :; fi

# P16: 反斜杠配置未创建任何目录（ws 下除 workspace.yaml 外应为空）
p16_bad=""
for c in P11 P13 P14 P15; do
  extra=$(ls -A "$WORK/$c/ws" 2>/dev/null | grep -v '^workspace\.yaml$')
  [ -n "$extra" ] && p16_bad="$p16_bad $c:[$extra]"
done
if [ -z "$p16_bad" ]; then
  record P16 "path: 反斜杠配置未创建任何目录" PASS
else
  record P16 "path: 反斜杠配置未创建任何目录" FAIL "created:$p16_bad"
fi

##############################################################################
# CLI 行为
##############################################################################

for s in "H1:$INIT" "H2:$CHECK" "H3:$SYNC"; do
  id="${s%%:*}"
  script="${s#*:}"
  run "help-$id" "$script" --help
  if expect "$id" "cli: $(basename "$script") --help 输出用法并退出 0" 0 "help-$id" "用法:"; then :; fi
done

# H4: 未知参数 -> 退出 2
run help-H4 "$CHECK" --bogus
if expect H4 "cli: 未知参数返回非零并提示" 2 help-H4 "未知参数"; then :; fi

# H5: 相对路径根目录（含空格）
setup_ws H5 "product-docs:my-product/product-docs"
mv "$WS" "$WORK/H5/root with space"
WS="$WORK/H5/root with space"
relroot="root with space"
parentdir="$WORK/H5"
(
  cd "$parentdir" || exit 1
  bash "$INIT" "$relroot" > "$LOGDIR/h5.log" 2>&1
)
RC=$?
if [ "$RC" -eq 0 ] && [ -d "$(repo_path my-product/product-docs)/.git" ]; then
  record H5 "cli: 支持相对路径根目录（含空格）" PASS
else
  record H5 "cli: 支持相对路径根目录（含空格）" FAIL "exit=$RC; log=h5.log"
fi

##############################################################################
# 汇总
##############################################################################

echo
echo "== summary: $TOTAL cases, $PASSED PASS, $FAILED FAIL, $NOTRUN NOT RUN =="
if [ "$FAILED" -gt 0 ]; then
  echo "== failed cases =="
  for r in "${RESULTS[@]}"; do
    case "$r" in
      *"|FAIL|"*) echo "   $r" ;;
    esac
  done
fi

if [ "${TEST_KEEP:-0}" = "1" ]; then
  echo "== kept work dir: $WORK =="
else
  cd / && rm -rf "$WORK" 2>/dev/null || true
fi

[ "$FAILED" -eq 0 ]
