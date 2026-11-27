#!/usr/bin/env bash
#
# workspace-sync.sh — 安全同步 Workspace 中的 Git 仓库（仅 fast-forward）
#
# 依赖：bash、git、yq v4
# 规则：WS-02 / WS-03 / WS-07 / WS-08 / WS-09 / WS-10
#       （standards/workspace-management.md）
#
# 安全边界：
#   - 同步前执行与 workspace-check 等价的安全检查；
#   - 仅当工作区干净、分支明确、无本地独有提交、无分叉、upstream 有效时才 pull --ff-only；
#   - 无法确认 ahead/behind（fetch 失败、FETCH_HEAD 不可解析、rev-list 失败）时一律停止，不 pull；
#   - 仓库路径经符号链接逃出 Workspace 根时停止，不删除、不替换该链接；
#   - 不 stash、不 commit、不 reset、不 rebase、不 merge、不 force push、不删除文件、不切换分支。
#
set -u -o pipefail

PROG="workspace-sync.sh"
TAG="[sync]"

usage() {
  cat <<'EOF'
用法:
  workspace-sync.sh [--help] [WORKSPACE_ROOT]

参数:
  WORKSPACE_ROOT   包含 workspace.yaml 的 Workspace 根目录。省略时使用当前目录。

行为:
  先对每个仓库执行与 workspace-check 等价的安全检查
  （含 git fetch <remote> <branch>，以 FETCH_HEAD 的 SHA 作为本次远端真实状态，
   不依赖 Remote Tracking Branch 是否被更新），然后：
    - 已是最新（ahead=0, behind=0）          跳过
    - 仅落后远端且工作区干净                  git pull --ff-only
    - 其余情况停止该仓库并报告原因：
      脏工作区 / 未跟踪文件 / 本地领先 / 分叉 / detached HEAD / 无 upstream /
      fetch 失败 / 无法确认 ahead-behind / 路径经符号链接越出 Workspace 根

  各仓库独立处理：单个仓库停止或失败不影响其他仓库已完成的同步，也不会回滚。

  repositories[].path 校验（三个脚本规则一致，全部在任何 Git 操作之前执行）：
    - 规范化：foo/./bar、foo//bar、foo/bar/ 均等价于 foo/bar
    - 拒绝：绝对路径、Windows 盘符路径、含 ".."、空路径、只有 "." 的路径、含反斜杠 "\" 的路径（分隔符统一用 "/"）
    - 规范化后完全相同 → 报错并指出冲突仓库名与路径
    - 互为父子目录（双向）→ 报错；foo 与 foobar 不算父子

退出码:
  0  全部仓库已同步或无需同步
  1  存在被停止或同步失败的仓库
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
# 安全策略：解析后越界或链接无法解析时直接停止，不删除、不替换任何链接。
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

# 与 workspace-check 等价的检查：收集状态到 ST_*
inspect_repo() {
  local dir="$1" rel="$2" out line x y fetch_out remote branch remote_tip
  ST_EXISTS=0; ST_VALID=0
  ST_BRANCH=""; ST_DETACHED=0; ST_UPSTREAM=""
  ST_STAGED=0; ST_UNSTAGED=0; ST_UNTRACKED=0
  ST_AHEAD=0; ST_BEHIND=0
  ST_REMOTE_STATE="unknown"
  ST_COMPARE_OK=0
  ST_HEAD_BEFORE=""
  ST_REMOTE_TIP=""
  ST_ERR=""

  # 真实路径边界检查必须先于存在性判断，避免把外部符号链接指向的仓库当成可同步目标。
  if ! check_path_within_root "$rel"; then
    ST_EXISTS=1
    ST_ERR="目标路径越界: $PATH_ERROR"
    return
  fi
  if [ ! -e "$dir" ]; then ST_ERR="路径不存在"; return; fi
  ST_EXISTS=1
  if ! is_repo_root "$dir"; then ST_ERR="不是有效 Git 仓库（根目录）"; return; fi
  ST_VALID=1

  if ST_BRANCH=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null); then
    :
  else
    ST_DETACHED=1
    ST_BRANCH="(detached HEAD)"
  fi
  ST_HEAD_BEFORE=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null) || ST_HEAD_BEFORE="(no commit)"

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
    ST_ERR="git status 执行失败"; return
  fi

  if ST_UPSTREAM=$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null); then
    remote="${ST_UPSTREAM%%/*}"
    branch="${ST_UPSTREAM#*/}"
    if [ -z "$remote" ] || [ "$remote" = "$ST_UPSTREAM" ] || [ -z "$branch" ]; then
      ST_UPSTREAM=""; ST_ERR="无法从 upstream 解析 remote/branch"; return
    fi
    # 显式 fetch 该分支：下载对象并写入 FETCH_HEAD。
    # 不依赖 Remote Tracking Branch 是否被更新，FETCH_HEAD 即本次获取的远端真实状态。
    if fetch_out=$(GIT_TERMINAL_PROMPT=0 git -C "$dir" fetch --quiet "$remote" "$branch" 2>&1); then
      if remote_tip=$(git -C "$dir" rev-parse --verify FETCH_HEAD 2>/dev/null); then
        if ST_AHEAD=$(git -C "$dir" rev-list --count "$remote_tip..HEAD" 2>/dev/null) \
           && ST_BEHIND=$(git -C "$dir" rev-list --count "HEAD..$remote_tip" 2>/dev/null); then
          case "$ST_AHEAD$ST_BEHIND" in
            ''|*[!0-9]*)
              ST_REMOTE_STATE="unknown"; ST_COMPARE_OK=0
              ST_ERR="ahead/behind 解析失败（远端状态未知）"
              return ;;
          esac
          ST_REMOTE_STATE="fresh"
          ST_COMPARE_OK=1
        else
          # 差异计算失败（例如本地 HEAD 无法解析）：不得视为"已同步"
          ST_REMOTE_STATE="unknown"; ST_COMPARE_OK=0
          ST_ERR="差异计算失败，无法确认 ahead/behind（本地可能尚无有效提交）"
          return
        fi
        ST_REMOTE_TIP="$remote_tip"
      else
        ST_REMOTE_STATE="unknown"
        ST_COMPARE_OK=0
        ST_ERR="无法确认远端分支 SHA（FETCH_HEAD 不可解析）"
        return
      fi
    else
      ST_REMOTE_STATE="unknown"
      ST_ERR="fetch 失败（远端状态未知）: ${fetch_out%%$'\n'*}"
      return
    fi
  else
    ST_UPSTREAM=""
    ST_ERR="没有 upstream"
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

  local synced=0 skipped=0 stopped=0 failed=0
  local idx name rel target reason pull_out head_after

  for idx in "${!REPO_NAMES[@]}"; do
    name="${REPO_NAMES[$idx]}"
    rel="${REPO_PATHS[$idx]}"
    target="$ROOT/$rel"

    inspect_repo "$target" "$rel"
    reason=""

    if [ "$ST_EXISTS" -eq 0 ]; then
      reason="路径不存在: $target"
    elif [ "$ST_VALID" -eq 0 ]; then
      reason="$ST_ERR"
    elif [ "$ST_DETACHED" -eq 1 ]; then
      reason="处于 detached HEAD"
    elif [ -z "$ST_UPSTREAM" ]; then
      reason="没有 upstream，无法确定远端分支"
    elif [ "$ST_REMOTE_STATE" != "fresh" ] || [ "$ST_COMPARE_OK" -ne 1 ]; then
      reason="${ST_ERR:-无法确认远端状态}"
    elif [ $((ST_STAGED + ST_UNSTAGED + ST_UNTRACKED)) -gt 0 ]; then
      reason="工作区不干净 (staged=$ST_STAGED unstaged=$ST_UNSTAGED untracked=$ST_UNTRACKED)"
    elif [ "$ST_AHEAD" -gt 0 ] 2>/dev/null && [ "$ST_BEHIND" -gt 0 ] 2>/dev/null; then
      reason="本地与远端分叉 (ahead=$ST_AHEAD behind=$ST_BEHIND)"
    elif [ "$ST_AHEAD" -gt 0 ] 2>/dev/null; then
      reason="本地领先远端 $ST_AHEAD 个提交（不会自动推送）"
    fi

    printf '\n== %s\n' "$name"
    printf '   path: %s\n' "$rel"
    printf '   branch: %s\n' "${ST_BRANCH:-(unknown)}"
    printf '   upstream: %s\n' "${ST_UPSTREAM:-(none)}"

    if [ -n "$reason" ]; then
      stopped=$((stopped + 1))
      printf '   status: STOPPED\n'
      printf '   reason: %s\n' "$reason"
      continue
    fi

    if [ "$ST_BEHIND" -eq 0 ]; then
      skipped=$((skipped + 1))
      printf '   status: SKIPPED (already up to date)\n'
      printf '   head: %s\n' "$ST_HEAD_BEFORE"
      continue
    fi

    printf '   behind: %s (will fast-forward)\n' "$ST_BEHIND"
    if pull_out=$(GIT_TERMINAL_PROMPT=0 git -C "$target" pull --ff-only --quiet 2>&1); then
      head_after=$(git -C "$target" rev-parse --short HEAD 2>/dev/null) || head_after="(unknown)"
      synced=$((synced + 1))
      printf '   status: SYNCED\n'
      printf '   head: %s -> %s\n' "$ST_HEAD_BEFORE" "$head_after"
    else
      failed=$((failed + 1))
      printf '   status: FAILED\n'
      printf '   reason: fast-forward 失败: %s\n' "${pull_out%%$'\n'*}"
    fi
  done

  printf '\n%s summary: %d synced, %d skipped, %d stopped, %d failed (total %d)\n' \
    "$TAG" "$synced" "$skipped" "$stopped" "$failed" "${#REPO_NAMES[@]}"

  if [ $((stopped + failed)) -gt 0 ]; then
    printf '%s 存在未同步的仓库，请按上述原因人工处理。\n' "$TAG" >&2
    exit 1
  fi
  exit 0
}

main "$@"
