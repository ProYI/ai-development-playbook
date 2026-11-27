#!/usr/bin/env bash
#
# workspace-check.sh — 检查 Workspace 中各配置仓库的 Git 状态，生成可读报告
#
# 依赖：bash、git、yq v4
# 规则：WS-02 / WS-03 / WS-07（standards/workspace-management.md）
#
# 只读边界（WS-07）：
#   - 不修改工作区文件、不切换分支、不创建/修改/删除 Commit、不修改分支指针；
#   - 允许执行 git fetch <remote> <branch>：仅下载对象并写入 FETCH_HEAD，
#     以 FETCH_HEAD 的 SHA 作为本次远端真实状态，不依赖 Remote Tracking Branch 是否被更新；
#   - 不执行 pull / merge / rebase / reset / push。
#
set -u -o pipefail

PROG="workspace-check.sh"
TAG="[check]"

usage() {
  cat <<'EOF'
用法:
  workspace-check.sh [--help] [WORKSPACE_ROOT]

参数:
  WORKSPACE_ROOT   包含 workspace.yaml 的 Workspace 根目录。省略时使用当前目录。

行为:
  逐个检查 repositories 中的仓库并输出报告：
    路径是否存在 / 路径是否越出 Workspace 根（符号链接）/ 是否为有效 Git 仓库 /
    当前分支 / 是否 detached HEAD / 工作区状态（含 staged、unstaged、untracked 文件明细）/
    upstream / ahead（含提交列表）/ behind / 是否分叉。
  工作区不干净时会列出具体文件：staged、unstaged、untracked 分开显示，
  文件名含空格可正确显示，重命名显示为 "旧路径 -> 新路径"（每类最多列 20 条）。
  比较远端前执行 git fetch <remote> <branch>，以 FETCH_HEAD 的 SHA 作为本次远端真实状态
  （不依赖 Remote Tracking Branch 是否被更新，不改工作区与当前分支）。
  fetch 失败或无法计算 ahead/behind 时该仓库标记为检查失败，不使用旧引用冒充最新状态。
  单个仓库异常不会中断其他仓库的检查。

  repositories[].path 校验（三个脚本规则一致，全部在任何 Git 操作之前执行）：
    - 规范化：foo/./bar、foo//bar、foo/bar/ 均等价于 foo/bar
    - 拒绝：绝对路径、Windows 盘符路径、含 ".."、空路径、只有 "." 的路径、含反斜杠 "\" 的路径（分隔符统一用 "/"）
    - 规范化后完全相同 → 报错并指出冲突仓库名与路径
    - 互为父子目录（双向）→ 报错；foo 与 foobar 不算父子

退出码:
  0  全部仓库正常
  1  存在风险（工作区不干净、ahead/behind、detached HEAD、无 upstream 等）
  2  存在检查失败（路径缺失、非 Git 仓库、fetch 失败）或环境/配置错误
EOF
}

die() {
  printf '%s ERROR: %s\n' "$TAG" "$*" >&2
  exit 2
}

require_yq() {
  command -v yq >/dev/null 2>&1 || die "未找到 yq。请安装 yq v4（https://github.com/mikefarah/yq）并加入 PATH。"
  local ver
  ver=$(yq --version 2>/dev/null) || die "无法执行 yq --version。"
  case "$ver" in
    *" v4."*) : ;;
    *) die "yq 版本不满足要求（需要 v4.x）。当前: $ver" ;;
  esac
  YQ_VERSION="${ver##* }"
}

norm_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1" 2>/dev/null || printf '%s' "$1"
  else
    printf '%s' "$1"
  fi
}

is_repo_root() {
  local dir="$1" top
  git -C "$dir" rev-parse --git-dir >/dev/null 2>&1 || return 1
  top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 1
  [ "$(norm_path "$(cd "$dir" && pwd -P)")" = "$(norm_path "$top")" ]
}

# 规范化仓库相对路径（纯 Bash，无外部依赖）。
#   - 去掉 "." 段、空段（// 与结尾 /），即 foo/./bar、foo//bar、foo/bar/ 都归一为 foo/bar
#   - 拒绝绝对路径、Windows 盘符路径、".." 穿越、空路径或只有 "." 的路径
# 成功时把结果写入 NORM_PATH，失败时写入 PATH_ERROR 并返回 1。
normalize_rel_path() {
  local p="$1" out="" comp rest
  PATH_ERROR=""
  if [ -z "$p" ]; then PATH_ERROR="路径为空"; return 1; fi
  case "$p" in
    /*) PATH_ERROR="不能是绝对路径"; return 1 ;;
    [A-Za-z]:*) PATH_ERROR="不能是 Windows 绝对路径"; return 1 ;;
  esac
  # 反斜杠在 Windows 下也可能被当作目录分隔符，会绕过按 "/" 分段的父子/重复判断，直接拒绝
  case "$p" in
    *'\'*) PATH_ERROR="不得包含反斜杠 '\\'，请统一使用 '/' 作为路径分隔符"; return 1 ;;
  esac
  rest="$p"
  while [ -n "$rest" ]; do
    comp="${rest%%/*}"
    if [ "$comp" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
    [ -z "$comp" ] && continue
    if [ "$comp" = "." ]; then continue; fi
    if [ "$comp" = ".." ]; then PATH_ERROR="不得包含 '..'"; return 1; fi
    if [ -z "$out" ]; then out="$comp"; else out="$out/$comp"; fi
  done
  if [ -z "$out" ]; then PATH_ERROR="规范化后为空（不能是 '.' 或只含分隔符）"; return 1; fi
  NORM_PATH="$out"
  return 0
}

# 判断 $1 是否为 $2 的严格上级目录（按路径段比较，纯字面比较，不受通配符影响）。
# "foo" 与 "foobar" 不是父子关系；"foo" 与 "foo/bar" 是。
is_path_prefix() {
  local a="$1" b="$2" plen
  [ "$a" = "$b" ] && return 1
  plen=$((${#a} + 1))
  [ "${b:0:$plen}" = "$a/" ]
}

# 给定绝对路径是否位于 Workspace 根目录内
is_within_root() {
  local p
  p=$(norm_path "$1")
  case "$p/" in
    "$ROOT_REAL/"*) return 0 ;;
  esac
  return 1
}

# 逐段检查相对路径中的符号链接，确保真实位置不逃出 Workspace 根。
check_path_within_root() {
  local rel="$1" cur="$ROOT_REAL" rest comp real
  PATH_ERROR=""
  rest="$rel"
  while [ -n "$rest" ]; do
    comp="${rest%%/*}"
    if [ "$comp" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
    [ -z "$comp" ] && continue
    cur="$cur/$comp"
    if [ -L "$cur" ]; then
      if ! real=$(cd -P "$cur" 2>/dev/null && pwd -P); then
        PATH_ERROR="路径包含无法解析的符号链接: $cur"
        return 1
      fi
      real=$(norm_path "$real")
      if ! is_within_root "$real"; then
        PATH_ERROR="路径经符号链接逃出 Workspace 根目录: $cur -> $real"
        return 1
      fi
      cur="$real"
    elif [ -e "$cur" ] && [ ! -d "$cur" ]; then
      PATH_ERROR="路径中间段不是目录: $cur"
      return 1
    fi
  done
  return 0
}

# 读取 git 的 NUL 分隔 name-status 输出，写入全局数组 TMP_LIST。
# NUL 分隔保证含空格的文件名不被拆分；重命名/复制显示为 "old -> new"。
# 用法: fill_list <git args...>
fill_list() {
  local st a b
  TMP_LIST=()
  while IFS= read -r -d '' st; do
    case "$st" in
      R*|C*)
        IFS= read -r -d '' a || break
        IFS= read -r -d '' b || break
        TMP_LIST+=("$st  $a -> $b")
        ;;
      *)
        IFS= read -r -d '' a || break
        TMP_LIST+=("$st  $a")
        ;;
    esac
  done < <("$@" 2>/dev/null)
}

load_config() {
  local config="$1" i name url path count repos_type
  [ -f "$config" ] || die "找不到配置文件: $config"
  yq e '.' < "$config" >/dev/null 2>&1 || die "workspace.yaml 不是合法 YAML: $config"

  repos_type=$(yq e '.repositories | type' < "$config" 2>/dev/null) || die "读取 .repositories 失败。"
  [ "$repos_type" = "!!seq" ] || die ".repositories 必须是数组。"

  count=$(yq -r '.repositories | length' < "$config" 2>/dev/null) || die "读取 repositories 数量失败。"
  case "$count" in
    ''|*[!0-9]*) die "repositories 数量非法: $count" ;;
  esac
  [ "$count" -ge 1 ] || die ".repositories 不能为空。"

  PRODUCT_NAME=$(yq -r '.product.name // ""' < "$config")
  DOCS_REPO=$(yq -r '.product.docs_repo // ""' < "$config")
  [ -n "$PRODUCT_NAME" ] || die "缺少 product.name。"
  [ -n "$DOCS_REPO" ] || die "缺少 product.docs_repo。"

  REPO_NAMES=(); REPO_URLS=(); REPO_PATHS=()
  for ((i = 0; i < count; i++)); do
    name=$(yq -r "$(printf '.repositories[%d].name // ""' "$i")" < "$config")
    url=$(yq -r "$(printf '.repositories[%d].url // ""' "$i")" < "$config")
    path=$(yq -r "$(printf '.repositories[%d].path // ""' "$i")" < "$config")

    [ -n "$name" ] || die "repositories[$i].name 为空。"
    [ -n "$url" ] || die "repositories[$i].url 为空（name=$name）。"
    [ -n "$path" ] || die "repositories[$i].path 为空（name=$name）。"
    case "$name$url$path" in
      *$'\n'*) die "repositories[$i] 含换行符，非法。" ;;
    esac
    # path 必须是相对路径、不得含 ".."，并规范化为唯一形式
    if ! normalize_rel_path "$path"; then
      die "repositories[$i].path 非法（name=$name）: $PATH_ERROR（原值: $path）"
    fi
    local norm="$NORM_PATH"

    local existing
    for existing in "${REPO_NAMES[@]}"; do
      [ "$existing" = "$name" ] && die "仓库名重复: $name"
    done

    # 规范化后的重复与父子嵌套检查（在任何 Git 操作之前）
    local j other
    for ((j = 0; j < ${#REPO_PATHS[@]}; j++)); do
      other="${REPO_PATHS[$j]}"
      if [ "$other" = "$norm" ]; then
        die "仓库路径冲突（规范化后重复）: '${REPO_NAMES[$j]}' 与 '$name' 都指向 '$norm'"
      fi
      if is_path_prefix "$other" "$norm"; then
        die "仓库路径冲突（父子嵌套）: '${REPO_NAMES[$j]}'($other) 是 '$name'($norm) 的上级目录"
      fi
      if is_path_prefix "$norm" "$other"; then
        die "仓库路径冲突（父子嵌套）: '$name'($norm) 是 '${REPO_NAMES[$j]}'($other) 的上级目录"
      fi
    done

    REPO_NAMES+=("$name"); REPO_URLS+=("$url"); REPO_PATHS+=("$norm")
  done

  local found=0
  for name in "${REPO_NAMES[@]}"; do
    [ "$name" = "$DOCS_REPO" ] && found=1
  done
  [ "$found" -eq 1 ] || die "product.docs_repo '$DOCS_REPO' 未出现在 repositories 中。"
}

# 收集单个仓库状态到全局变量 ST_*
inspect_repo() {
  local dir="$1" rel="$2" out line x y fetch_out remote branch remote_tip a
  ST_STATUS="OK"
  ST_ERRORS=""
  ST_BRANCH=""
  ST_DETACHED=0
  ST_UPSTREAM=""
  ST_STAGED=0; ST_UNSTAGED=0; ST_UNTRACKED=0
  ST_STAGED_LIST=(); ST_UNSTAGED_LIST=(); ST_UNTRACKED_LIST=()
  ST_AHEAD=0; ST_BEHIND=0
  ST_AHEAD_LIST=""
  ST_REMOTE_STATE="unknown"

  if ! check_path_within_root "$rel"; then
    ST_STATUS="FAIL"; ST_ERRORS="目标路径越界: $PATH_ERROR"; return
  fi
  if [ ! -e "$dir" ]; then
    ST_STATUS="FAIL"; ST_ERRORS="路径不存在"; return
  fi
  if ! is_repo_root "$dir"; then
    ST_STATUS="FAIL"; ST_ERRORS="不是有效 Git 仓库（根目录）"; return
  fi

  if ST_BRANCH=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null); then
    :
  else
    ST_DETACHED=1
    ST_BRANCH="(detached HEAD)"
    ST_STATUS="WARN"
    ST_ERRORS="处于 detached HEAD"
  fi

  if out=$(git -C "$dir" status --porcelain 2>/dev/null); then
    while IFS= read -r line; do
      [ -z "$line" ] && continue
      x=${line:0:1}; y=${line:1:1}
      if [ "$x" = "?" ] && [ "$y" = "?" ]; then
        ST_UNTRACKED=$((ST_UNTRACKED + 1))
      else
        [ "$x" != " " ] && [ "$x" != "?" ] && ST_STAGED=$((ST_STAGED + 1))
        [ "$y" != " " ] && [ "$y" != "?" ] && ST_UNSTAGED=$((ST_UNSTAGED + 1))
      fi
    done <<< "$out"
  else
    ST_STATUS="FAIL"; ST_ERRORS="git status 执行失败"; return
  fi
  if [ $((ST_STAGED + ST_UNSTAGED + ST_UNTRACKED)) -gt 0 ]; then
    [ "$ST_STATUS" = "OK" ] && ST_STATUS="WARN"
    ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }工作区不干净"
  fi

  # 修改文件明细（NUL 分隔，文件名含空格也能完整保留；重命名显示 old -> new）
  fill_list git -C "$dir" diff --cached --name-status -z
  ST_STAGED_LIST=(${TMP_LIST[@]+"${TMP_LIST[@]}"})
  fill_list git -C "$dir" diff --name-status -z
  ST_UNSTAGED_LIST=(${TMP_LIST[@]+"${TMP_LIST[@]}"})
  TMP_LIST=()
  while IFS= read -r -d '' a; do
    TMP_LIST+=("??  $a")
  done < <(git -C "$dir" ls-files --others --exclude-standard -z 2>/dev/null)
  ST_UNTRACKED_LIST=(${TMP_LIST[@]+"${TMP_LIST[@]}"})

  if ST_UPSTREAM=$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null); then
    remote="${ST_UPSTREAM%%/*}"
    branch="${ST_UPSTREAM#*/}"
    if [ -z "$remote" ] || [ "$remote" = "$ST_UPSTREAM" ] || [ -z "$branch" ]; then
      ST_UPSTREAM=""; ST_STATUS="FAIL"; ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }无法从 upstream 解析 remote/branch"
      return
    fi
    # 显式 fetch 该分支：下载对象并写入 FETCH_HEAD。
    # 不依赖 Remote Tracking Branch 是否被更新，FETCH_HEAD 即本次获取的远端真实状态。
    if fetch_out=$(GIT_TERMINAL_PROMPT=0 git -C "$dir" fetch --quiet "$remote" "$branch" 2>&1); then
      if remote_tip=$(git -C "$dir" rev-parse --verify FETCH_HEAD 2>/dev/null); then
        if ST_AHEAD=$(git -C "$dir" rev-list --count "$remote_tip..HEAD" 2>/dev/null) \
           && ST_BEHIND=$(git -C "$dir" rev-list --count "HEAD..$remote_tip" 2>/dev/null); then
          case "$ST_AHEAD$ST_BEHIND" in
            ''|*[!0-9]*)
              ST_STATUS="FAIL"; ST_REMOTE_STATE="unknown"
              ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }ahead/behind 解析失败"
              return ;;
          esac
          # 只有比较成功才认为远端状态可信
          ST_REMOTE_STATE="fresh"
        else
          ST_AHEAD="?"; ST_BEHIND="?"
          ST_STATUS="FAIL"; ST_REMOTE_STATE="unknown"
          ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }rev-list 执行失败（本地可能尚无提交）"
          return
        fi
        if [ "$ST_AHEAD" -gt 0 ] 2>/dev/null; then
          [ "$ST_STATUS" = "OK" ] && ST_STATUS="WARN"
          ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }本地领先远端 $ST_AHEAD 个提交"
          ST_AHEAD_LIST=$(git -C "$dir" log --oneline --no-decorate "$remote_tip..HEAD" 2>/dev/null | head -n 20)
        fi
        if [ "$ST_BEHIND" -gt 0 ] 2>/dev/null; then
          [ "$ST_STATUS" = "OK" ] && ST_STATUS="WARN"
          ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }本地落后远端 $ST_BEHIND 个提交"
        fi
        if [ "$ST_AHEAD" -gt 0 ] 2>/dev/null && [ "$ST_BEHIND" -gt 0 ] 2>/dev/null; then
          ST_STATUS="WARN"
          ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }本地与远端已分叉"
        fi
      else
        ST_STATUS="FAIL"
        ST_REMOTE_STATE="unknown"
        ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }无法确认远端分支 SHA（FETCH_HEAD 不可解析）"
      fi
    else
      ST_STATUS="FAIL"
      ST_REMOTE_STATE="unknown"
      ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }fetch 失败（远端状态未知）: ${fetch_out%%$'\n'*}"
    fi
  else
    ST_UPSTREAM=""
    [ "$ST_STATUS" = "OK" ] && ST_STATUS="WARN"
    ST_ERRORS="${ST_ERRORS:+$ST_ERRORS; }没有 upstream（无法比较远端）"
  fi
}

# 打印一组文件（最多 20 条，其余折叠为计数）
print_file_list() { # $1 = 标签，其余 = 条目
  local label="$1"; shift
  local total=$# n=0 f
  [ "$total" -eq 0 ] && return 0
  printf '     %s (%d):\n' "$label" "$total"
  for f in "$@"; do
    n=$((n + 1))
    [ "$n" -gt 20 ] && break
    printf '       %s\n' "$f"
  done
  [ "$total" -gt 20 ] && printf '       ... 还有 %d 个未显示\n' "$((total - 20))"
  return 0
}

print_repo_report() {
  local name="$1" rel="$2" target="$3"
  printf '\n== %s\n' "$name"
  printf '   path: %s\n' "$rel"
  printf '   branch: %s\n' "${ST_BRANCH:-(unknown)}"
  if [ "$ST_DETACHED" -eq 1 ]; then
    printf '   detached: yes\n'
  else
    printf '   detached: no\n'
  fi
  if [ "$ST_STAGED$ST_UNSTAGED$ST_UNTRACKED" = "000" ]; then
    printf '   working tree: clean\n'
  else
    printf '   working tree: dirty (staged=%s unstaged=%s untracked=%s)\n' "$ST_STAGED" "$ST_UNSTAGED" "$ST_UNTRACKED"
    print_file_list staged ${ST_STAGED_LIST[@]+"${ST_STAGED_LIST[@]}"}
    print_file_list unstaged ${ST_UNSTAGED_LIST[@]+"${ST_UNSTAGED_LIST[@]}"}
    print_file_list untracked ${ST_UNTRACKED_LIST[@]+"${ST_UNTRACKED_LIST[@]}"}
  fi
  printf '   upstream: %s\n' "${ST_UPSTREAM:-(none)}"
  printf '   ahead: %s\n' "$ST_AHEAD"
  if [ -n "$ST_AHEAD_LIST" ]; then
    printf '%s\n' "$ST_AHEAD_LIST" | sed 's/^/     - /'
  fi
  printf '   behind: %s\n' "$ST_BEHIND"
  if [ "$ST_AHEAD" -gt 0 ] 2>/dev/null && [ "$ST_BEHIND" -gt 0 ] 2>/dev/null; then
    printf '   diverged: yes\n'
  else
    printf '   diverged: no\n'
  fi
  printf '   remote state: %s\n' "$ST_REMOTE_STATE"
  printf '   status: %s\n' "$ST_STATUS"
  printf '   error/warning: %s\n' "${ST_ERRORS:-(none)}"
  # target 仅用于排查，避免误读相对路径
  if [ "$ST_STATUS" = "FAIL" ] && [ ! -e "$target" ]; then
    printf '   resolved path: %s\n' "$target"
  fi
}

main() {
  local root=""
  case "${1:-}" in
    -h|--help) usage; exit 0 ;;
    -*) printf '%s ERROR: 未知参数: %s\n\n' "$TAG" "$1" >&2; usage >&2; exit 2 ;;
    "") root="$PWD" ;;
    *) root="$1" ;;
  esac

  require_yq
  [ -d "$root" ] || die "Workspace 根目录不存在: $root"
  ROOT=$(cd "$root" && pwd -P) || die "无法进入目录: $root"
  ROOT=$(norm_path "$ROOT")
  ROOT_REAL="$ROOT"
  CONFIG="$ROOT/workspace.yaml"

  load_config "$CONFIG"
  printf '%s workspace.yaml OK (yq %s)\n' "$TAG" "$YQ_VERSION"
  printf '%s product=%s docs_repo=%s repositories=%d\n' "$TAG" "$PRODUCT_NAME" "$DOCS_REPO" "${#REPO_NAMES[@]}"

  local ok=0 warn=0 fail=0 idx name rel target
  for idx in "${!REPO_NAMES[@]}"; do
    name="${REPO_NAMES[$idx]}"
    rel="${REPO_PATHS[$idx]}"
    target="$ROOT/$rel"
    inspect_repo "$target" "$rel"
    print_repo_report "$name" "$rel" "$target"
    case "$ST_STATUS" in
      OK) ok=$((ok + 1)) ;;
      WARN) warn=$((warn + 1)) ;;
      *) fail=$((fail + 1)) ;;
    esac
  done

  printf '\n%s summary: %d ok, %d warning, %d failed (total %d)\n' "$TAG" "$ok" "$warn" "$fail" "${#REPO_NAMES[@]}"

  if [ "$fail" -gt 0 ]; then
    printf '%s 存在检查失败的仓库。\n' "$TAG" >&2
    exit 2
  fi
  if [ "$warn" -gt 0 ]; then
    printf '%s 存在需要关注的仓库（风险/待同步/待推送）。\n' "$TAG" >&2
    exit 1
  fi
  exit 0
}

main "$@"
