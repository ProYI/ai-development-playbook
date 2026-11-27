# Scripts 测试记录（Batch 3）

## 如何运行

```bash
# 需要 yq v4 在 PATH 中
bash scripts/tests/run-tests.sh

# Git Bash / MSYS 下建议显式指定测试根目录（原因见"环境说明"）
TEST_ROOT_BASE=D:/tmp bash scripts/tests/run-tests.sh

# 保留临时目录便于排查
TEST_KEEP=1 bash scripts/tests/run-tests.sh
```

测试脚本自建 bare 远端、seed 仓库与 Workspace，全部位于临时目录；结束后自动清理，
**不触碰任何真实业务仓库**。不引入测试框架，仅使用 bash + git + yq。

## 测试环境（本次执行）

| 项 | 值 |
|---|---|
| 操作系统 | Windows 11 (win32) |
| Shell | GNU bash 5.3.15 (x86_64-pc-cygwin，Git Bash) |
| Git | 2.55.0.windows.3 |
| yq | v4.44.3（mikefarah/yq，临时目录下载，仅用于本次测试） |
| 执行命令 | `TEST_ROOT_BASE=D:/tmp bash scripts/tests/run-tests.sh` |
| 执行时间 | 2026-11-20（Batch 3 最终收尾） |
| 结果 | **89 cases, 89 PASS, 0 FAIL, 0 NOT RUN** |

> 用例数演进：初版 42 项 → 配置校验（V1~V9）与 CLI（H1~H5）后 56 项 →
> 符号链接边界（I9~I12b）、文件明细（C13~C14）、比较失败必须停止（S12~S12c）后 70 项 →
> 路径规范化与冲突检查（P1~P10）后 82 项 → 反斜杠路径拒绝（P11~P16）后 **89 项**。
> **当前记录以 89/89 为准。**

## 用例与结果

### 依赖检查

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| D1 | yq v4 正常 | 输出 `yq v4.x`，退出 0 | 输出 `yq v4.44.3`，退出 0 | PASS |
| D2 | yq 不存在 | 明确报错，退出 2 | `ERROR: 未找到 yq...`，退出 2 | PASS |
| D3 | yq 版本不符（伪造 `yq 3.4.1`） | 明确报错，退出 2 | `yq 版本不满足要求（需要 v4.x）`，退出 2 | PASS |

### init-workspace.sh

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| I1 | 全新 Workspace 单仓库 | 克隆成功，`1 cloned`，退出 0 | 一致 | PASS |
| I2 | 多仓库初始化 | `3 cloned, 0 skipped, 0 failed` | 一致 | PASS |
| I3 | 重复执行（幂等） | `0 cloned, 3 skipped`，退出 0 | 一致 | PASS |
| I3b | 重复执行不改动已有仓库 | HEAD 不变、本地文件保留 | 一致 | PASS |
| I5 | 目标路径存在但非 Git 仓库 | 报错，退出 1，不删除目录 | 输出 `目标路径已存在但不是 Git 仓库`，退出 1 | PASS |
| I5b | 非 Git 目录内容保留 | `existing.txt` 仍存在 | 一致 | PASS |
| I6 | 单仓库克隆失败 | 退出 1，成功仓库保留 | 输出 `clone 失败`，退出 1，另一仓库已克隆 | PASS |
| I6b | 失败仓库未创建 | 失败路径不存在 | 一致 | PASS |
| I7 | 修复配置后重跑 | `1 cloned, 1 skipped`，退出 0 | 一致 | PASS |
| I8 | 路径含空格 | `2 cloned`，退出 0 | 一致 | PASS |
| I8b | 空格路径目录正确克隆 | `.git` 存在 | 一致 | PASS |
| I9 | 目标路径本身是指向 Workspace 外的符号链接 | 退出 1，输出 `越界` | 一致 | PASS |
| I9b | 未通过外部符号链接在 Workspace 外创建仓库 | 外部目录无 `.git`，符号链接保留 | 一致 | PASS |
| I10 | 目标路径的父目录是指向 Workspace 外的符号链接 | 退出 1，输出 `越界` | 一致 | PASS |
| I10b | 未在外部父目录下创建仓库 | 外部目录无子目录，符号链接保留 | 一致 | PASS |
| I11 | 符号链接指向 Workspace 内部 | 正常克隆，`1 cloned`，退出 0 | 一致 | PASS |
| I11b | 内部符号链接克隆落在 Workspace 内 | 目标目录 `.git` 存在 | 一致 | PASS |
| I12 | 普通相对路径未被边界检查误伤 | `1 cloned`，退出 0 | 一致 | PASS |
| I12b | 普通相对路径克隆位置正确 | 目标目录 `.git` 存在 | 一致 | PASS |

> I9~I11 依赖环境支持创建真实符号链接。若 Windows 未开启开发者模式导致 `ln -s` 失败，
> 用例记为 NOT RUN（而非 FAIL），其余用例照常执行。

### workspace-check.sh

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| C1 | 全部正常 | `2 ok, 0 warning, 0 failed`，退出 0 | 一致 | PASS |
| C2 | 未暂存修改 | 报告 `unstaged=1`，退出 1 | 一致 | PASS |
| C3 | 已暂存修改 | 报告 `staged=1`，退出 1 | 一致 | PASS |
| C4 | 未跟踪文件 | 报告 `untracked=1`，退出 1 | 一致 | PASS |
| C5 | 本地未推送提交 | `ahead: 1` 并列出提交，退出 1 | 列出 `local-only commit` | PASS |
| C6 | 本地落后远端 | `behind: 1`，退出 1 | 一致 | PASS |
| C7 | 本地与远端分叉 | `diverged: yes`，退出 1 | 一致 | PASS |
| C8 | 无 upstream | `upstream: (none)`，退出 1 | 一致 | PASS |
| C9 | detached HEAD | `detached: yes`，退出 1 | 一致 | PASS |
| C10 | fetch 失败 | 标记远端状态未知，退出 2 | `fetch 失败（远端状态未知）` | PASS |
| C11 | 单仓库异常不影响其他仓库 | 两仓库结果都输出，退出 2 | 一致 | PASS |
| C11b | 异常与正常结果同时输出 | 日志含两仓库 | 一致 | PASS |
| C12 | 检查不改变现场 | HEAD / 分支 / 工作区 / 提交数不变 | 一致 | PASS |
| C13 | 按 staged/unstaged/untracked 列出修改文件 | 输出 `staged (1):` 等分类 | 一致 | PASS |
| C13b | 含空格文件名完整显示且未错分 | `staged file.txt`、`untracked file.txt` 各自归位 | 一致 | PASS |
| C14 | 重命名显示源与目标 | 输出 `README.md -> renamed readme.md` | 一致 | PASS |

### workspace-sync.sh

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| S1 | 已是最新 | `SKIPPED`，退出 0 | 一致 | PASS |
| S2 | 落后且干净 | `SYNCED`，退出 0 | 一致 | PASS |
| S2b | fast-forward 后 HEAD 等于远端 | 本地 SHA == 远端 SHA | 一致 | PASS |
| S3 | 未提交修改 | `STOPPED`，退出 1 | 一致 | PASS |
| S3b | 停止后本地修改保留 | 修改内容仍在 | 一致 | PASS |
| S4 | 未跟踪文件 | `STOPPED`（`untracked=1`），退出 1 | 一致 | PASS |
| S5 | 已暂存修改 | `STOPPED`（`staged=1`），退出 1 | 一致 | PASS |
| S6 | 本地领先远端 | `STOPPED`（领先远端），退出 1 | 一致 | PASS |
| S6b | 未对远端推送 | 远端 SHA 不变 | 一致 | PASS |
| S7 | 分叉 | `STOPPED`（分叉），退出 1 | 一致 | PASS |
| S8 | 无 upstream | `STOPPED`，退出 1 | 一致 | PASS |
| S9 | detached HEAD | `STOPPED`，退出 1 | 一致 | PASS |
| S10 | fetch 失败 | `STOPPED`，退出 1 | 一致 | PASS |
| S11 | 多仓库部分成功/部分停止 | `1 synced, 0 skipped, 1 stopped`，退出 1 | 一致 | PASS |
| S11b | 被停止的仓库未被改动 | 本地 HEAD == 远端 | 一致 | PASS |
| S12 | 无法计算 ahead/behind（本地 HEAD 为 unborn，rev-list 必然失败） | `STOPPED`，退出 1 | 一致 | PASS |
| S12b | 比较失败时未误报 SKIPPED / SYNCED | 日志中不含 `SKIPPED`、`SYNCED` | 一致 | PASS |
| S12c | 比较失败时未执行 pull | HEAD 仍指向 `refs/heads/orphan-unborn`（该 ref 仍不存在），远端 SHA 不变 | 一致 | PASS |

### 配置校验（init-workspace.sh，克隆前报错）

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| V1 | 缺少 `product.name` | 退出 2，`缺少 product.name` | 一致 | PASS |
| V2 | `repositories: []` | 退出 2，`不能为空` | 一致 | PASS |
| V3 | 仓库名重复 | 退出 2，`仓库名重复` | 一致 | PASS |
| V4 | `docs_repo` 不在 repositories 中 | 退出 2，`未出现在 repositories 中` | 一致 | PASS |
| V5 | `path` 为绝对路径 `/abs/path` | 退出 2，`不能是绝对路径` | 一致 | PASS |
| V6 | `path` 含 `..` | 退出 2，`不得包含 '..'` | 一致 | PASS |
| V7 | 非法 YAML | 退出 2，`不是合法 YAML` | 一致 | PASS |
| V8 | `repositories` 是映射而非数组 | 退出 2，`必须是数组` | 一致 | PASS |
| V9 | 校验失败时未执行任何克隆 | 目标目录不存在 | 一致 | PASS |

### 路径规范化与冲突检查（P 组）

三个脚本共用同一套路径校验（`normalize_rel_path()` + `is_path_prefix()`），本组同时覆盖 init / check / sync。

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| P1 | `foo` 与 `./foo` 规范化后重复 | 退出 2，`规范化后重复` | 一致 | PASS |
| P2 | `foo/` 与 `foo` 规范化后重复 | 退出 2，`规范化后重复` | 一致 | PASS |
| P3 | `foo` 与 `foo/bar` 父子嵌套 | 退出 2，`父子嵌套` | 一致 | PASS |
| P4 | `foo/bar` 与 `foo` 反向配置顺序 | 退出 2，`父子嵌套` | 一致 | PASS |
| P5 | `foo` 与 `foobar` 合法相邻 | `2 cloned`，退出 0 | 一致 | PASS |
| P5b | `foo` 与 `foobar` 目录各自独立创建 | 两个目录都有 `.git` | 一致 | PASS |
| P6 | 别名 + 空格组合路径 `my dir//sub/./repo/` | `1 cloned`，退出 0 | 一致 | PASS |
| P6b | 别名路径实际落地 | 目录为 `my dir/sub/repo` | 一致 | PASS |
| P7 | `path: .` | 退出 2，`规范化后为空` | 一致 | PASS |
| P8 | **workspace-check** 拒绝规范化后重复（`foo//bar` 与 `foo/bar`） | 退出 2，`规范化后重复` | 一致 | PASS |
| P9 | **workspace-sync** 拒绝父子嵌套（`svc` 与 `svc/api`） | 退出 2，`父子嵌套` | 一致 | PASS |
| P10 | 配置非法时不创建任何仓库目录 | P1/P2/P3/P4/P7 的路径均不存在 | 一致 | PASS |
| P11 | 反斜杠路径 `foo\bar` | 退出 2，`不得包含反斜杠` | 一致 | PASS |
| P12 | 正斜杠对照 `foo/bar` | `1 cloned`，退出 0 | 一致 | PASS |
| P12b | 正斜杠路径克隆位置正确 | `foo/bar/.git` 存在 | 一致 | PASS |
| P13 | `foo/bar` 与 `foo\bar` 混用 | 整体拒绝，退出 2（不视为两个独立合法路径） | 一致 | PASS |
| P14 | **workspace-check** 拒绝 `svc\api` | 退出 2，`不得包含反斜杠` | 一致 | PASS |
| P15 | **workspace-sync** 拒绝 `svc\api` | 退出 2，`不得包含反斜杠` | 一致 | PASS |
| P16 | 反斜杠配置不创建任何目录 | 各 ws 下除 `workspace.yaml` 外为空 | 一致 | PASS |

### CLI 行为

| ID | 测试项 | 预期 | 实际 | 结果 |
|---|---|---|---|---|
| H1 | `init-workspace.sh --help` | 输出用法，退出 0 | 一致 | PASS |
| H2 | `workspace-check.sh --help` | 输出用法，退出 0 | 一致 | PASS |
| H3 | `workspace-sync.sh --help` | 输出用法，退出 0 | 一致 | PASS |
| H4 | 未知参数 `--bogus` | 退出 2，提示未知参数 | 一致 | PASS |
| H5 | 相对路径根目录（含空格） | 克隆成功，退出 0 | 一致 | PASS |

## 未覆盖 / 限制

| 项 | 状态 | 说明 |
|---|---|---|
| 真实远程（HTTPS/SSH）克隆与 fetch | NOT RUN | 测试使用本地 bare 仓库作为远端；网络认证、SSH key、防火墙等场景未验证 |
| macOS / Linux 实机运行 | NOT RUN | 仅在 Windows + Git Bash 环境执行；脚本无平台特定命令（`cygpath` 仅在存在时使用） |
| 大型仓库 / 超多仓库性能 | NOT RUN | 未做性能测试 |
| 同一仓库被两个 Workspace 同时使用 | NOT RUN | 属使用场景约束，非脚本职责 |

## 环境说明与已知风险（重要）

本次在 Windows + Git Bash（PortableGit 1.2.0 捆绑的 git 2.55.0.windows.3）下发现：

- **裸 `git fetch <remote>`（无 refspec）不落地对象与 Remote Tracking Branch**：命令返回 0 并打印
  `a..b main -> origin/main`，但 `refs/remotes/<remote>/<branch>` 与对象均未更新。
- **`git fetch <remote> <branch>`（显式分支）正常**：会下载对象并写入 `FETCH_HEAD`。
- `git pull --ff-only` 正常。

因此两个脚本统一采用：

1. 先 `git fetch <remote> <branch>`（显式分支，不依赖默认 refspec）；
2. 以 `FETCH_HEAD`（本次 fetch 的远端真实 tip）作为比较基准，用
   `git rev-list --count <tip>..HEAD` / `HEAD..<tip>` 计算 ahead / behind。

这比依赖 Remote Tracking Branch 更稳妥：即使某个 Git 构建不更新 tracking ref，结论仍基于本次真实 fetch 结果。
**残余风险**：若远端在 fetch 与后续操作之间再次变化，结论会滞后；脚本不重试、不猜测，按"本次 fetch 快照"报告。

另注：Git Bash 下 `pwd` 返回 `/d/x` 而原生 git 需要 `D:/x`，脚本与测试均通过 `cygpath -m` 统一为 `D:/x` 风格。

### 跨平台兼容处理

- **不使用 `md5sum`**：C12 直接比较 `git status --porcelain` 的字符串结果（macOS 默认无 `md5sum`，只有 `md5`）。
- **符号链接用例**：Windows 下 `ln -s` 依赖开发者模式或管理员权限。测试先尝试创建并校验 `test -L`，
  不成功则把 I9~I11 记为 NOT RUN 而不是 FAIL，避免环境差异造成假失败。
  本次执行环境可创建真实符号链接（`cd -P` 可正确解析），I9~I11b 均实际执行并通过。
- **临时目录**：`mktemp -d` 默认落在 `/tmp`，原生 git 会解析为 `<当前盘>:/tmp`，因此建议 `TEST_ROOT_BASE=D:/tmp`。
