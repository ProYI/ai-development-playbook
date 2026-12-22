# Scripts — Workspace 基础脚本（Batch 3）

三个脚本用于管理由多个独立 Git 仓库组成的 Workspace：初始化、状态检查、安全同步。
协议与安全边界见 `standards/workspace-management.md`（规则 WS-01 ~ WS-10）。

## 依赖

| 依赖 | 要求 |
|---|---|
| Bash | 3.2+（macOS 自带版本可用；Windows 使用 Git Bash） |
| Git | 2.x |
| yq | **v4**（mikefarah/yq，`yq --version` 输出 `v4.x`） |

每个脚本启动时都会检查 yq 是否存在、版本是否为 v4；缺失或版本不符时输出明确错误并以退出码 `2` 结束。
**不提供自定义 YAML 解析降级方案。**

安装 yq v4（示例）：

```bash
# macOS
brew install yq
# Windows (scoop)
scoop install yq
# Linux
sudo snap install yq
```

## 配置 workspace.yaml

1. 在 Workspace 根目录复制示例文件：

   ```bash
   cp workspace.yaml.example workspace.yaml
   ```

2. 修改仓库清单：

   ```yaml
   product:
     name: my-product
     docs_repo: product-docs      # 必须出现在 repositories[].name 中
   repositories:
     - name: product-docs
       url: git@github.com:me/my-product-docs.git
       path: my-product/product-docs   # 相对 Workspace 根目录
     - name: backend-user
       url: git@github.com:me/backend-user.git
       path: my-product/backend-user
   defaults:
     main_branch: main
   ```

约束：

- `name` 唯一；
- `path` 为相对路径，**先规范化再比较**：`foo/./bar`、`foo//bar`、`foo/bar/` 都等价于 `foo/bar`；
- 拒绝绝对路径、Windows 盘符路径、含 `..`、空路径、只有 `.` 的路径、**含反斜杠 `\` 的路径**（统一用 `/`，避免 Windows 下 `\` 被当作分隔符绕过冲突检查）；
- 路径可以包含空格；
- **规范化后不得重复**：`foo` 与 `./foo`、`foo/` 与 `foo` 都算冲突，报错时会指出冲突的仓库名与路径；
- **不得互为父子目录**：`foo` 与 `foo/bar` 冲突（双向都拒绝）；按路径段判断，`foo` 与 `foobar` 不算父子；
- 路径的**真实位置**必须在 Workspace 根目录内：任一段是符号链接时，脚本会解析真实路径，越界即停止（不创建、不删除、不替换该链接）；
- 仓库 URL 只写在 `workspace.yaml`，脚本中不硬编码任何地址。

三个脚本使用**同一套**路径校验逻辑（纯 Bash 实现，无额外依赖），且都在任何克隆或 Git 操作之前执行。配置非法时退出码 `2`，不创建目录、不执行 clone / fetch / pull。

脚本启动时会先校验配置（YAML 可解析、字段完整、`docs_repo` 存在、路径合法），明显非法配置在克隆前就报错。

## 使用方法

三个脚本的调用方式一致：

```bash
bash scripts/init-workspace.sh   [WORKSPACE_ROOT]
bash scripts/workspace-check.sh  [WORKSPACE_ROOT]
bash scripts/workspace-sync.sh   [WORKSPACE_ROOT]
```

- `WORKSPACE_ROOT`：包含 `workspace.yaml` 的目录，省略时使用**当前目录**。
- `--help`：打印用法说明，退出码 `0`。
- 也可直接执行：`./scripts/init-workspace.sh ~/work/my-product`。
- **可执行位**：本仓库 Git Index 中四个脚本（含 `scripts/tests/run-tests.sh`）均为 `100755`，
  可用 `git ls-files -s scripts/*.sh scripts/tests/*.sh` 复查。
- **分发方式**：本项目通过 Git 仓库分发，推荐 `git clone <repository-url>` 获取。
  Git 会按 Index 中记录的文件模式恢复可执行权限，clone 后可直接 `./scripts/xxx.sh` 执行；
  脚本中均带 `#!/usr/bin/env bash`，用 `bash scripts/xxx.sh` 调用同样可用。
- 若你的环境提示 `Permission denied`，说明文件系统上的可执行位丢失，执行
  `chmod +x scripts/*.sh scripts/tests/*.sh` 即可恢复（不影响 Git 索引）。
- Windows 下 `core.fileMode` 默认为 `false`，新增脚本 `git add` 会记录成 `100644`，
  需用 `git update-index --chmod=+x <file>` 显式修正后再提交。

### 1. init-workspace.sh

读取 `workspace.yaml`，按配置初始化各仓库：

| 目标路径状态 | 行为 |
|---|---|
| 不存在 | 创建父目录并 `git clone` |
| 已存在且是有效 Git 仓库根 | 跳过，仅报告当前分支（不覆盖、不重置） |
| 已存在但不是 Git 仓库 | 报错并列出目录内容，**不删除**，交用户处理 |
| 路径经符号链接越出 Workspace 根 | 报错并停止该仓库，**不创建、不删除、不替换链接** |
| 路径配置冲突（规范化重复 / 父子嵌套） | **在克隆前整体退出**（退出码 2），不创建任何目录 |

- 幂等：重复执行不会重复克隆，也不会改动已有仓库的分支与工作区。
- 单个仓库失败不影响其他仓库；已成功克隆的仓库保留，修复后可重跑继续。

### 2. workspace-check.sh

逐个仓库输出报告：路径、分支、是否 detached HEAD、工作区状态（staged/unstaged/untracked
**计数与文件明细**）、upstream、ahead（含提交列表）、behind、是否分叉、远端状态、结论与原因。最后输出汇总。

- 工作区不干净时按 staged / unstaged / untracked 分类列出具体文件，每类最多 20 条；
- 文件名含空格可正确显示（内部使用 NUL 分隔读取），重命名显示为 `旧路径 -> 新路径`；
- 启动时执行与 init 相同的路径校验（规范化、重复、父子嵌套、符号链接边界），配置非法直接退出 `2`；
- 比较远端前执行 `git fetch <remote> <branch>`，以 **`FETCH_HEAD`** 的 SHA 作为本次远端真实状态，**不依赖 Remote Tracking Branch 是否被更新**；
- 使用 upstream 实际指向的 remote，不假设一定叫 `origin`；
- 没有 upstream 时明确报告，不猜测远端分支；
- fetch 失败、`FETCH_HEAD` 不可解析或无法计算 ahead/behind 时，该仓库标记为检查失败（远端状态未知），**不会用旧引用冒充最新状态**；
- 单个仓库异常不中断其他仓库的检查。

### 3. workspace-sync.sh

先执行与 check 等价的安全检查，再决定动作：

| 情况 | 动作 |
|---|---|
| 工作区干净、仅落后远端 | `git pull --ff-only` |
| 已与远端一致 | 跳过 |
| 工作区不干净（含未跟踪文件） | 停止并报告 |
| 本地领先远端 / 分叉 / detached HEAD / 无 upstream / fetch 失败 | 停止并报告 |
| 无法确认 ahead/behind（rev-list 失败、本地 HEAD 无法解析、FETCH_HEAD 不可解析） | **停止**（绝不当作"已是最新"跳过，绝不 pull） |
| 路径经符号链接越出 Workspace 根 | 停止并报告，不动该路径 |
| 路径配置冲突（规范化重复 / 父子嵌套） | **在同步前整体退出**（退出码 2），不执行任何 fetch / pull |

- 各仓库独立处理，单个仓库停止或失败不会回滚其他仓库已完成的同步；
- 不 stash、不自动 commit、不 reset、不 rebase、不 merge、不 force push、不删除文件、不切换分支。

## 安全边界

- **不覆盖已有目录**，**不删除用户文件**，**不重置本地分支**；
- **不穿越符号链接越出 Workspace 根**：路径任一段为符号链接时按真实路径判断，越界即停止，不创建/删除/替换链接；
- 不自动 Merge / Rebase / Force Push（规则 G-05、WS-09、WS-10）；
- check 只允许 `git fetch <remote> <branch>`（仅下载对象并写 `FETCH_HEAD`），以 `FETCH_HEAD` 为比较基准，不改变工作区、当前分支与提交历史（WS-07）；
- sync 只做 fast-forward 拉取；无法确认 ahead/behind 时一律停止，不做任何"乐观跳过"。

## 退出码

| 脚本 | 0 | 1 | 2 |
|---|---|---|---|
| init-workspace.sh | 全部成功（含跳过） | 存在失败的仓库 | 环境/配置错误 |
| workspace-check.sh | 全部仓库正常 | 存在风险（脏工作区、ahead/behind、detached、无 upstream） | 存在检查失败（路径缺失、路径越界、非 Git 仓库、fetch 失败、无法确认远端状态）或环境/配置错误 |
| workspace-sync.sh | 全部已同步或无需同步 | 存在被停止或失败的仓库 | 环境/配置错误 |

## 常见错误与处理

| 现象 | 原因 | 处理 |
|---|---|---|
| `未找到 yq` | 未安装或不在 PATH | 安装 yq v4 并加入 PATH |
| `yq 版本不满足要求（需要 v4.x）` | 装的是 yq v3（如 Python 版 yq） | 换成 mikefarah yq v4 |
| `workspace.yaml 不是合法 YAML` | 缩进/语法错误 | 用 `yq e '.' workspace.yaml` 定位 |
| `repositories 数量非法` / `.repositories 必须是数组` | 结构写错 | 对照 `workspace.yaml.example` |
| `仓库路径冲突（规范化后重复）` | 两个 `path` 规范化后相同，如 `foo` 与 `./foo` | 改成不同目录 |
| `仓库路径冲突（父子嵌套）` | 一个仓库目录在另一个里面，如 `foo` 与 `foo/bar` | 改成平级目录，不要嵌套 |
| `repositories[i].path 非法` | 空路径、只有 `.`、含 `..`、含反斜杠 `\`、绝对路径 | 改成 Workspace 内的普通相对路径，分隔符统一用 `/` |
| `product.docs_repo 'x' 未出现在 repositories 中` | 文档仓库名不匹配 | 修正 `docs_repo` 或仓库名 |
| `目标路径已存在但不是 Git 仓库` | 目录被占用/放错位置 | 人工确认后移走或改用其他 path，脚本不会删除 |
| `目标路径越界` / `路径经符号链接逃出 Workspace 根目录` | `path` 的某一段是指向 Workspace 外的符号链接 | 修正 `workspace.yaml` 的 `path`，或由你自行处理该链接；脚本不会删除或替换它 |
| `差异计算失败，无法确认 ahead/behind` | 本地 HEAD 无法解析（如 unborn branch）、`rev-list` 失败 | 先人工确认仓库状态；sync 不会据此跳过或 pull |
| `clone 失败` | URL 不可达、无权限、SSH key 未配置 | 修正 URL/凭据后重跑 |
| `fetch 失败（远端状态未知）` | 网络/权限问题 | 修复后重跑；不要手动 reset |
| `本地与远端分叉` | 双方各有提交 | 人工决定合并或变基，脚本不处理 |
| Windows 下 `git` 把 `/tmp/x` 解析成 `D:/tmp/x` | Git Bash 路径风格差异 | 传 Windows 风格路径（如 `D:/work/ws`），脚本内部已统一为 `D:/x` 风格 |

## 测试

```bash
# 需要 yq v4 在 PATH 中
bash scripts/tests/run-tests.sh
python3 scripts/tests/test-claim-check.py
```

- 测试全部在临时目录中构造 bare 远端与本地仓库，不触碰真实业务仓库；
- Git Bash/MSYS 下建议显式指定测试根目录：`TEST_ROOT_BASE=D:/tmp bash scripts/tests/run-tests.sh`；
- 用例与结果记录见 `scripts/tests/README.md`。


## claim-check.py：认领的只读机械证据（Batch4C）

依赖Python3与Git；不依赖yq解析Markdown，不是测试Runner移植。权威规则是task-management T-17。支持`preflight`、`candidate`、`verify`：明确docs根/已配置remote名/branch/Feature/Task/新Session/执行环境/原Owner；自动在`features/`下按`features/[<group>/...]FEATURE-NNN-<slug>/`（`<slug>`必填、`FEATURE-NNN`全产品唯一）解析目标Feature目录并在输出JSON返回`feature_dir`；candidate须真实C/父tip，verify可按唯一精确subject独立定位（缺失/多候选不回退HEAD）。正式模板只解析唯一§1基本信息，跨Feature查重ID；检查依赖、文件集合、SHA/branch、fresh包含及当前身份。`--code-repo ROOT BRANCH FULL_SHA`可重复，`--record`只允许明确获准handoff/decisions/progress。

```bash
python3 scripts/claim-check.py --help
# 实际带参调用见skills/session-start/SKILL.md §3c；所有变量必须来自真实配置/身份/授权。
```

输出JSON：退出0=机械PASS，1=明确FAIL，2=UNKNOWN/BLOCKED。所有输出`write_permission=false`：不执行完整Close/Resume/Q授权/产品决策，只给Skill必要证据；禁止用其PASS豁免路径专属前置。只允许fetch/读取Git对象，不创建Session、改Owner、Commit/Push、checkout/reset/清理；错误不回显可能含凭据的Git transport stderr。完整流程按Skill与T-17执行，不自行授权。

只读调用设置`GIT_OPTIONAL_LOCKS=0`，避免`git status`刷新用户Index缓存；TC-153独立复现旧副作用并核对修复后的真实Index字节SHA不变。
