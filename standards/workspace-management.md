# Workspace Management — Workspace 与多仓库管理规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §3
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义 Workspace 的组织结构、`workspace.yaml` 配置、多仓库初始化、检查与同步规则，支持多个独立 Git 仓库组成一个产品，并保证同步操作安全。

**适用范围**：产品级 Workspace 目录及 `scripts/` 下的三个脚本（init / check / sync）。

**边界**：Workspace 外层目录不强制初始化 Git；不把多个仓库伪装成一个仓库；不将所有代码仓库放进同一个 Git 仓库。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Workspace | 一个产品的工作空间目录，含 product-docs 与若干代码仓库 |
| product-docs | 产品级文档的唯一 Git 仓库（需求、Feature、Task、Session、Handoff、契约） |
| workspace.yaml | Workspace 配置：产品信息、仓库清单（名称、URL、路径） |

**目录结构**：

```text
workspace/
├── workspace.yaml
├── ai-development-playbook/        # 通用规范（可选）
└── my-product/
    ├── product-docs/
    ├── frontend-web/
    └── backend-user/
```

**文档归属**（Baseline §3 唯一权威表）：产品需求 / 跨仓库设计 / Feature、Task、Session、Handoff / 跨仓库契约 → product-docs；仓库内部实现、数据库设计、编码规范、AGENTS.md → 各代码仓库；通用 AI 研发规范 → ai-development-playbook。

---

## 3. workspace.yaml

**规则 WS-01**：仓库 URL 不得硬编码在脚本中；所有仓库地址只出现在 `workspace.yaml`。

**规则 WS-02（解析依赖）**：脚本使用 **yq** 解析 `workspace.yaml`。每个脚本启动时必须：
1. 检查 `yq` 是否存在；
2. 校验版本满足要求（yq v4，即 `yq --version` 输出 `v4.x`）；
3. 依赖缺失或版本不符时，**明确报错并退出（非零退出码）**。

**不实现**自定义 YAML 解析降级方案，避免配置解析错误。

**规则 WS-03**：脚本必须支持路径中包含空格（引用变量、避免不安全拼接）。

`workspace.yaml` 结构（完整示例随 Batch 3 提供 `workspace.yaml.example`）：

```yaml
product:
  name: my-product
  docs_repo: product-docs
repositories:
  - name: product-docs
    url: git@github.com:me/my-product-docs.git
    path: my-product/product-docs
  - name: backend-user
    url: git@github.com:me/backend-user.git
    path: my-product/backend-user
defaults:
  main_branch: main
```

字段约定：`name` 唯一；`path` 相对 Workspace 根；`docs_repo` 指向文档仓库名。

`path` 校验约定（`init-workspace.sh` / `workspace-check.sh` / `workspace-sync.sh` 规则一致，且全部在任何克隆或 Git 操作之前执行）：

- **规范化**：`foo/./bar`、`foo//bar`、`foo/bar/` 均等价于 `foo/bar`，按规范化后的形式比较与落盘；
- **拒绝**：绝对路径、Windows 盘符路径、含 `..` 的路径、空路径、只有 `.` 的路径、**含反斜杠 `\` 的路径**（Windows 下 `\` 也可能被当作分隔符，会绕过按 `/` 分段的父子与重复判断，因此一律拒绝并要求统一使用 `/`）；
- **重复**：规范化后完全相同的两个 `path` 视为冲突，必须报错并指出冲突的仓库名与路径；
- **父子嵌套**：两个 `path` 互为父子目录（任一方是另一方的上级）视为冲突，必须报错；按路径段判断，`foo` 与 `foobar` **不是**父子关系；
- **无副作用**：配置非法时不得创建目录、不得执行 `clone` / `fetch` / `pull`、不得改变任何 Git 状态。

---

## 4. 初始化（init-workspace.sh）

**规则 WS-04**：只克隆不存在的仓库；已存在的目录跳过克隆、仅做有效性检查并报告。**不覆盖已有目录，不重置本地分支。**

**规则 WS-05**：目标路径已存在但不是有效 Git 仓库时，报错并列出该目录内容供用户确认，不得自动删除。

**规则 WS-06**：任一仓库克隆失败时，输出明确的错误信息并以非零退出码结束；已克隆部分保留（幂等重跑可继续）。

## 5. 检查（workspace-check.sh）

每个仓库检查并报告：

1. 路径存在且是有效 Git 仓库；
2. 当前分支；
3. 工作区是否干净（列出修改文件）；
4. 本地与远端差异（需先 fetch，不切换分支）;
5. 未推送提交（ahead 数量与列表）。

**规则 WS-07（检查只读边界）**：检查不得改变用户工作现场：

- 不修改用户工作区文件；
- 不切换当前分支；
- 不创建、修改或删除本地业务 Commit；
- 不修改用户分支指针；
- **允许执行 `git fetch`** 获得真实远端状态（fetch 不改变工作区、当前分支与提交历史）。实现约定：使用显式分支形式 `git fetch <remote> <branch>`，以 **`FETCH_HEAD`** 的 SHA 作为本次获取的远端真实快照，**不依赖 Remote Tracking Branch 是否被更新**（部分 Git 版本下裸 fetch 或远端跟踪引用的更新并不可靠）；
- **不允许** `pull`、`merge`、`rebase`、`reset` 或其他改变工作区和业务分支的操作。

输出结构化报告 + 汇总退出码（全部正常 0，存在风险非零）。

## 6. 同步（workspace-sync.sh）

**规则 WS-08**：同步前**必须先执行与 workspace-check 等价的安全检查**；仅在以下条件全部满足时才执行同步（fast-forward 拉取）：

- 工作区干净；
- 当前分支明确且非分叉；
- 无未推送的本地独有提交（behind-only）。

**规则 WS-09**：存在未提交修改、本地独有 Commit 或分支分叉时，**停止自动同步**，输出原因，交用户处理；不自动覆盖、不 reset、不 stash 强推、不擅自切换用户正在使用的分支。

**规则 WS-10**：同步只做 `git pull --ff-only` 级别的安全操作；需要 merge / rebase 的场景一律报告并等待用户。

---

## 7. 异常处理

| 异常 | 处理 |
|---|---|
| workspace.yaml 缺失或格式错误 | yq 解析失败 → 报错退出 |
| 仓库 URL 不可达 | 报错、非零退出；已克隆部分保留 |
| sync 时远端变更与本地分叉 | 停止，报告双方 HEAD，用户处理 |
| 脚本运行环境缺少依赖 | 启动时检查并明确报错退出 |

---

## 8. 与其他规范的关系

- Resume 前的仓库获取、原电脑回归同步 → `handoff.md`
- 各仓库的分支与提交规则 → `git-workflow.md`
- 脚本实现与测试 → `scripts/`（Batch 3 交付）

---

## 9. 示例

**初始化输出示例**：

```text
[init] workspace.yaml OK (yq v4.44.3)
[init] product-docs: cloned
[init] backend-user: exists, valid git repo, branch=main, skipped
[init] done: 1 cloned, 1 skipped, 0 failed
```

**sync 拒绝示例**：

```text
[sync] backend-user: working tree not clean (3 modified files)
[sync] ABORT: unsafe to sync. Resolve manually or commit first.
exit 2
```
