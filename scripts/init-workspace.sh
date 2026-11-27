#!/usr/bin/env bash
#
# init-workspace.sh — 按 workspace.yaml 初始化 Workspace 中的 Git 仓库
#
# 依赖：bash、git、yq v4
# 规则：WS-01 / WS-02 / WS-03 / WS-04 / WS-05 / WS-06
#       （standards/workspace-management.md）
#
# 安全边界：
#   - 只克隆不存在的仓库；已存在的目录绝不覆盖、不删除、不重置。
#   - 已存在但不是 Git 仓库的路径：报错并列出内容，交用户处理。
#   - 仓库路径做真实路径边界检查：任一段是符号链接且解析后逃出 Workspace 根时停止，
#     不创建、不删除、不替换该链接，也不把外部仓库当成"已存在"而跳过。
#   - 任一仓库失败不影响其他仓库，最终返回非零退出码。
#
set -u -o pipefail

PROG="init-workspace.sh"
TAG="[init]"

usage() {
  cat <<'EOF'
用法:
  init-workspace.sh [--help] [WORKSPACE_ROOT]

参数:
  WORKSPACE_ROOT   包含 workspace.yaml 的 Workspace 根目录。省略时使用当前目录。

行为:
  读取 WORKSPACE_ROOT/workspace.yaml，逐个处理 repositories：
    - 目标路径不存在      创建父目录并 git clone
    - 已存在且是有效仓库  跳过，仅检查并报告（不覆盖、不重置本地分支）
    - 已存在但不是仓库    报错并列出该目录内容，不删除、不自动清理
    - 路径越出 Workspace  任一段为符号链接且真实位置在 Workspace 外时停止（不创建、不删除、不替换链接）

  任一仓库失败时继续处理其他仓库；已成功克隆的仓库保留，重复执行可安全继续。

  repositories[].path 校验（三个脚本规则一致，全部在克隆/Git 操作之前执行）：
    - 规范化：foo/./bar、foo//bar、foo/bar/ 均等价于 foo/bar
    - 拒绝：绝对路径、Windows 盘符路径、含 ".."、空路径、只有 "." 的路径、含反斜杠 "\" 的路径（分隔符统一用 "/"）
    - 规范化后完全相同（如 foo 与 ./foo）→ 报错并指出冲突仓库名与路径
    - 互为父子目录（如 foo 与 foo/bar，双向）→ 报错；foo 与 foobar 不算父子

退出码:
  0  全部成功（含跳过）
  1  存在失败的仓库
  2  环境或配置错误（yq 缺失/版本不符、workspace.yaml 无效等）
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
  YQ_VERSION="${ver##* }"   # 例如 "v4.44.3"
}

# 路径规范化：Git Bash / cygwin 下 git 返回 "D:/x" 而 pwd 返回 "/d/x"，用 cygpath -m
# 统一为混合风格（D:/x）。其他平台（无 cygpath）保持原样。
norm_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1" 2>/dev/null || printf '%s' "$1"
  else
    printf '%s' "$1"
  fi
}

# 判断目录本身是否为 Git 仓库根（而非位于其他仓库内部）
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
# 相对路径不含 '..' 也可能经由符号链接逃逸，因此必须做真实路径边界检查。
# 安全策略：越界或链接无法解析时直接停止；不删除、不替换、不创建任何链接。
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

# 校验并加载 workspace.yaml，填充 REPO_NAMES / REPO_URLS / REPO_PATHS
load_config() {
  local config="$1" i name url path count
  [ -f "$config" ] || die "找不到配置文件: $config"

  yq e '.' < "$config" >/dev/null 2>&1 || die "workspace.yaml 不是合法 YAML: $config"

  local repos_type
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

  REPO_NAMES=()
  REPO_URLS=()
  REPO_PATHS=()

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

    # 规范化后的重复与父子嵌套检查（在任何克隆/Git 操作之前）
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

    REPO_NAMES+=("$name")
    REPO_URLS+=("$url")
    REPO_PATHS+=("$norm")
  done

  local found=0
  for name in "${REPO_NAMES[@]}"; do
    [ "$name" = "$DOCS_REPO" ] && found=1
  done
  [ "$found" -eq 1 ] || die "product.docs_repo '$DOCS_REPO' 未出现在 repositories 中。"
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

  local cloned=0 skipped=0 failed=0
  local idx name url rel target parent branch out

  for idx in "${!REPO_NAMES[@]}"; do
    name="${REPO_NAMES[$idx]}"
    url="${REPO_URLS[$idx]}"
    rel="${REPO_PATHS[$idx]}"
    target="$ROOT/$rel"

    # 真实路径边界检查必须在存在性判断之前：
    # 否则一个指向 Workspace 外部的符号链接会被当成"已存在的合法仓库"而跳过。
    if ! check_path_within_root "$rel"; then
      printf '%s %s: ERROR 目标路径越界: %s\n' "$TAG" "$name" "$PATH_ERROR" >&2
      printf '%s   脚本不会创建、删除或替换该路径上的符号链接，请人工确认 workspace.yaml 的 path。\n' "$TAG" >&2
      failed=$((failed + 1))
      continue
    fi

    if [ -e "$target" ] || [ -L "$target" ]; then
      if is_repo_root "$target"; then
        branch=$(git -C "$target" symbolic-ref --short -q HEAD 2>/dev/null) || branch="(detached HEAD)"
        printf '%s %s: exists, valid git repo, branch=%s, skipped\n' "$TAG" "$name" "$branch"
        skipped=$((skipped + 1))
      else
        printf '%s %s: ERROR 目标路径已存在但不是 Git 仓库: %s\n' "$TAG" "$name" "$target" >&2
        printf '%s   directory contents (请人工确认后处理，脚本不会删除):\n' "$TAG" >&2
        if [ -d "$target" ]; then
          ls -A "$target" 2>/dev/null | head -n 20 | sed 's/^/    /' >&2
        else
          printf '    (not a directory)\n' >&2
        fi
        failed=$((failed + 1))
      fi
      continue
    fi

    parent=$(dirname "$target")
    if ! mkdir -p "$parent"; then
      printf '%s %s: ERROR 无法创建父目录: %s\n' "$TAG" "$name" "$parent" >&2
      failed=$((failed + 1))
      continue
    fi

    if out=$(git clone --quiet -- "$url" "$target" 2>&1); then
      branch=$(git -C "$target" symbolic-ref --short -q HEAD 2>/dev/null) || branch="(detached HEAD)"
      printf '%s %s: cloned (branch=%s)\n' "$TAG" "$name" "$branch"
      cloned=$((cloned + 1))
    else
      printf '%s %s: ERROR clone 失败: %s\n' "$TAG" "$name" "$out" >&2
      printf '%s   url: %s\n' "$TAG" "$url" >&2
      failed=$((failed + 1))
    fi
  done

  printf '%s done: %d cloned, %d skipped, %d failed\n' "$TAG" "$cloned" "$skipped" "$failed"

  if [ "$failed" -gt 0 ]; then
    printf '%s 存在失败仓库，请修复后重新执行（已成功的仓库不会被重复克隆）。\n' "$TAG" >&2
    exit 1
  fi
  exit 0
}

main "$@"
