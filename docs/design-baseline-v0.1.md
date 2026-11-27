# AI Development Playbook
## Design Baseline v0.1

- **版本**：0.1
- **状态**：设计基线已确认，正式规范待编写
- **定位**：个人 AI 辅助软件研发协作规范
- **核心技术**：Git + Markdown + YAML + Skills + Shell Scripts

---

## 1. 项目目标

建立一套与 AI 编码工具无关的研发协作工作流，使一个开发者能够组织多个 AI Session 协同完成软件研发。

核心目标：

1. 支持 Claude Code、Codex 等不同 AI 编码工具。
2. 支持多个 Session 分工、并行和接力。
3. 支持多个独立 Git 仓库组成一个产品。
4. 支持跨电脑恢复未完成的研发任务。
5. 通过文档实现阶段交接，不依赖聊天记录。
6. 通过 Skills 和脚本逐步自动化研发流程。
7. 保留人工决策权，不构建复杂的自动 Agent 编排平台。

### 设计原则

- **工具无关**：不依赖某个 AI 工具的专有 Session 机制。
- **文档驱动**：研发状态通过文件持久化。
- **Git 为代码事实来源**：不以聊天记录判断代码状态。
- **人工负责决策**：需求范围、关键设计、最终验收由用户决定。
- **任务与 Session 解耦**：任务不依赖某个 Session 存活。
- **自动收尾**：正常结束或移交时必须执行标准收尾流程。
- **渐进自动化**：先用 Git 和 Markdown 跑通，再引入脚本和 Hooks。

---

## 2. 整体架构

采用三层结构：

### L1：全局研发规范

`ai-development-playbook/`

负责跨项目、跨工具复用的研发流程、任务管理、Session 生命周期、Git 协作规则和 Skills。

### L2：产品工作空间

`my-product/`

负责组织一个产品涉及的多个 Git 仓库。

### L3：任务上下文

存放在产品文档仓库的 Feature 目录中。

负责具体需求、技术设计、任务拆分、开发进度、Session 交接和最终交付。

---

## 3. Workspace 与多仓库组织

一个产品对应一个 Workspace，一个 Workspace 可以包含多个独立 Git 仓库。

```text
workspace/
├── ai-development-playbook/
└── my-product/
    ├── product-docs/
    ├── frontend-web/
    ├── frontend-client/
    ├── frontend-miniprogram/
    ├── backend-user/
    ├── backend-order/
    └── backend-payment/
```

约定：

- Workspace 外层目录不强制初始化 Git。
- 每个代码仓库保留独立 Git 历史、分支和发布周期。
- 一个产品使用一个独立的 `product-docs` Git 仓库。
- 通用 Playbook 与产品业务文档分离。
- 不将所有代码仓库放进同一个 Git 仓库。

### 文档归属

| 内容 | 存放位置 |
|---|---|
| 产品需求 | product-docs |
| 跨仓库技术设计 | product-docs |
| 产品级架构决策 | product-docs |
| Feature、Task、Session | product-docs |
| 跨仓库接口契约 | product-docs |
| 仓库内部技术设计 | 对应代码仓库 |
| 数据库设计细节 | 对应代码仓库 |
| 编码规范、AGENTS.md | 对应代码仓库 |
| 通用 AI 研发规范 | ai-development-playbook |

### Workspace 配置

通过 `workspace.yaml` 维护产品信息、仓库清单、仓库路径及文档仓库配置。

- `init-workspace.sh`：检查并克隆缺失仓库，不覆盖已有仓库。
- `workspace-sync.sh`：检查和同步已有仓库。
- 第一版默认先检查，再执行安全同步；发现本地修改、分支分叉或未推送提交时，不允许自动覆盖。

---

## 4. 研发流程

通用流程：

1. Requirement：需求分析
2. Design：技术设计
3. Approval：方案确认
4. Planning：任务规划
5. Implementation：开发与验证
6. Delivery：交付与归档

根据任务复杂度选择流程：

| 复杂度 | 流程 |
|---|---|
| S | 分析、修改、测试、交付 |
| M | 需求、设计、任务拆分、开发、审查、交付 |
| L | 完整流程，支持人工审批、并行开发和集成验证 |

流程复杂度由任务决定，而不是由 AI 工具决定。

---

## 5. 任务层级

任务层级：

```text
Feature
└── Task
    └── Subtask
```

- **Feature**：一个完整业务需求或工程改造。
- **Task**：一个可独立交付的工作包。
- **Subtask**：可以分配给 Session 执行的具体工作单元。
- **Session**：执行载体，不属于任务层级。

一个 Task 可以由多个 Session 先后执行；一个 Session 可以执行多个 Subtask。第一版建议一个 Session 聚焦一个主要 Task。

### Task 状态

- `TODO`：尚未准备
- `READY`：依赖满足，可以执行
- `IN_PROGRESS`：执行中
- `BLOCKED`：受阻
- `REVIEW`：等待审查
- `DONE`：完成
- `CANCELLED`：取消

Task 的 Owner 是当前认领它的 Session，不是永久归属。

开发过程中允许新增 Subtask，但必须记录原因、来源和影响。影响需求范围、架构或验收标准时，必须请求人工确认。

---

## 6. Session 生命周期

Session 状态：

- `ACTIVE`：正在执行
- `PAUSED`：主动暂停
- `BLOCKED`：执行受阻
- `TRANSFERRED`：工作现场已移交
- `CLOSED`：正常结束

核心 Skills：

- `session-start`
- `session-checkpoint`
- `session-close`
- `session-transfer`
- `session-resume`

### Session Start

1. 读取 Playbook 相关规范。
2. 读取 Feature 需求、设计和 Task。
3. 检查当前 Task 是否可以认领。
4. 读取最近 Handoff。
5. 检查相关 Git 仓库现场。
6. 认领任务并开始执行。

### Session Checkpoint

开发过程中重要节点记录：

- 当前进度
- 已完成内容
- 未完成内容
- 遇到的问题
- 重要发现
- 风险
- 下一步计划

### Session Close

1. 检查 Git 分支、工作区、变更文件。
2. 更新 Task 和 Subtask 状态。
3. 登记 Issue、Hotfix 和重要设计变化。
4. 更新 Session 记录。
5. 更新 Handoff。
6. 检查文档和状态一致性。
7. 标记 Session 为 `CLOSED`。

正常 Close 不等于自动 Commit、Push 或 Merge。不得擅自清理未提交修改。

---

## 7. 多 Session 协作

引入轻量 Feature Coordinator，可以由用户或临时 AI Session 担任。

职责：

- 维护 Feature 整体状态。
- 分配和调整 Task。
- 汇总 Session 进度。
- 处理跨 Task 依赖和冲突。
- 更新 Feature 级设计和交付状态。

协作规则：

- 不同模块、不同文件可以并行。
- 公共接口应先约定，再分工。
- 同一个核心文件尽量串行修改。
- 不建议多个 Session 共用同一个 Git 工作区。
- 并行开发优先使用独立分支或 Git Worktree。
- 每个 Session 独占自己的 Session 记录。
- 每个 Task 使用独立文件，避免并发覆盖。

第一版不实现自动 Session 调度。

---

## 8. Git 协作规范

### 分支策略

一个 Feature 在每个涉及的 Git 仓库使用对应 Feature 分支。每个仓库独立提交、推送和合并。

示例：

```text
product-docs:
  feature/FEATURE-001-login

backend-user:
  feature/FEATURE-001-login

frontend-web:
  feature/FEATURE-001-login
```

### Commit Message

采用简化 Conventional Commits：

```text
wip(TASK-001): checkpoint before session transfer
feat(TASK-001): implement login API
fix(TASK-001): handle expired token
docs(FEATURE-001): update API contract
test(TASK-001): add login service tests
```

### WIP Commit

允许未完成代码提交到远端 Feature 分支。

规则：

1. WIP Commit 是工作现场保存点。
2. WIP 不代表任务完成。
3. WIP 不代表测试通过。
4. WIP 不允许直接合并主分支。
5. Handoff 必须记录真实测试状态。
6. 完成任务后正常进行 Review 和 Delivery。

### Git 安全规则

- 不自动执行 `git reset --hard`。
- 不自动丢弃本地修改。
- 不自动覆盖未提交代码。
- 不擅自强制 Push。
- 不自动 Merge 到主分支。
- 发现分支分叉时先报告并等待处理。

---

## 9. 多电脑 Session Transfer

核心原则：

**Git 保存代码现场，Product Docs 保存研发现场，Handoff 连接两者。**

### Transfer 流程

原电脑执行 `session-transfer`。

#### 阶段 A：准备

1. 停止当前 Session 的代码修改。
2. 检查所有相关仓库。
3. 为未完成修改创建 WIP Commit。
4. 推送相关仓库。
5. 记录分支、Commit SHA 和工作区状态。

#### 阶段 B：确认

只有所有相关仓库推送成功后：

1. 更新 Task Owner。
2. 更新 Session 记录。
3. 更新 Handoff。
4. 更新 Git Snapshot。
5. 推送 Product Docs。
6. 标记 Transfer 为 `COMPLETED`。
7. 将原 Session 标记为 `TRANSFERRED`。

如果中途失败，保留 `PREPARING` 状态和已完成的仓库记录，允许恢复，不得伪装成交接成功。

### Handoff Git Snapshot

```markdown
## Git Snapshot

| Repository | Branch | Commit | Push Status |
|---|---|---|---|
| product-docs | feature/FEATURE-001-login | abc1234 | pushed |
| backend-user | feature/FEATURE-001-login | def5678 | pushed |
| frontend-web | feature/FEATURE-001-login | ghi9012 | pushed |

## Working Tree

All repositories: clean

## Transfer

- Transfer ID: TRANSFER-001
- From: SESSION-A
- To: pending
- Status: COMPLETED
```

> **v0.1.x 澄清（Batch 4A，不改变本节设计意图）**：上述示例中的短 SHA 仅为示意。正式规范要求 Git Snapshot 的 **Commit 列代码仓库行为完整 40 位 SHA**，**product-docs 行在 Transfer 完成态写 `SELF`、其他快照（Checkpoint / Close / A1 PREPARING）写 `PENDING`**（该行的真实 SHA 由承载它的那次 Commit 决定，无法自指）。定义、Pre-Commit（P1~P12）/ Post-Commit（Q1~Q8）校验与 SELF 定位流程（S1~S10）见 `standards/handoff.md` 规则 H-13；本条只澄清取值格式，不改变「Transfer 完成态作为单一 Commit 原子持久化」的原设计。

### Resume 流程

新电脑执行 `session-resume`：

1. 检查 Transfer 状态。
2. 检查 Task Owner。
3. 检查本地 Git 工作区。
4. 获取指定 Feature 分支。
5. 核对 Commit SHA。
6. 读取最新 Handoff。
7. 检查需求、设计、Task 和 Issue。
8. 认领任务。
9. 开始继续开发。

### 回到原电脑

原电脑必须先停止旧 Session，再执行 Workspace 同步和现场恢复。

禁止让已 `TRANSFERRED` 的旧 Session 自动恢复写入权限。

如果本地有未提交修改、独有 Commit 或分支分叉，停止自动同步，交由用户处理。

---

## 10. 异常与 Hotfix 管理

开发中发现的问题分类：

- 当前 Task 范围内的问题：直接修复并记录。
- 当前任务外的紧急问题：建立独立 HOTFIX Task。
- 不紧急的问题：登记 ISSUE。
- 重要设计变化：记录 Decision、影响和人工批准。

Hotfix 是独立任务，必须记录来源、原因、优先级和关联问题。

---

## 11. 文档组织

Feature 文档结构：

```text
features/
└── FEATURE-001/
    ├── requirement.md
    ├── design.md
    ├── decisions.md
    ├── issues.md
    ├── progress.md
    ├── handoff.md
    ├── contracts/
    ├── tasks/
    ├── sessions/
    └── delivery.md
```

各文件职责：

- `requirement.md`：需求与验收标准。
- `design.md`：技术方案和架构设计。
- `decisions.md`：重要决策及其依据。
- `issues.md`：问题和待处理事项。
- `progress.md`：关键研发事件。
- `handoff.md`：最新工作现场快照。
- `tasks/`：Task 与 Subtask。
- `sessions/`：每个 Session 的独立记录。
- `contracts/`：跨仓库接口契约。
- `delivery.md`：最终交付记录。

不要求读取全部 Git 历史。新 Session 优先读取规范、当前任务上下文、最近 Handoff 和 Git 现场，按需查看其他记录。

---

## 12. v0.1 文件结构

```text
ai-development-playbook/
├── README.md
├── docs/
│   └── design-baseline-v0.1.md
├── standards/
│   ├── workflow.md
│   ├── task-management.md
│   ├── session-lifecycle.md
│   ├── collaboration.md
│   ├── git-workflow.md
│   ├── workspace-management.md
│   ├── exception.md
│   └── handoff.md
├── templates/
│   ├── requirement.md
│   ├── design.md
│   ├── task.md
│   ├── session.md
│   ├── handoff.md
│   ├── review.md
│   └── delivery.md
├── skills/
│   ├── feature-planning/
│   ├── task-execution/
│   ├── session-start/
│   ├── session-checkpoint/
│   ├── session-close/
│   ├── session-transfer/
│   ├── session-resume/
│   └── code-review/
└── scripts/
    ├── init-workspace.sh
    ├── workspace-check.sh
    └── workspace-sync.sh
```

---

## 13. 暂不纳入 v0.1 的能力

- 自动 Agent 编排平台。
- 自动 Session 调度。
- 自动 Git Merge。
- 自动清理本地分支和工作区。
- 数据库形式的任务管理。
- 自动扫描所有仓库并生成完整上下文。
- 分布式锁服务。
- 复杂的跨仓库事务系统。
- 自动化发布平台。

并发认领可以在后续通过 Git 锁文件或原子脚本增强。

---

## 14. 实施阶段

### P1：规范

完成标准文档，明确流程、状态、角色和约束。

### P2：模板

完成 Requirement、Design、Task、Session、Handoff、Review、Delivery 模板。

### P3：Skills

实现 Feature Planning、Task Execution、Session Start、Checkpoint、Close、Transfer、Resume、Code Review。

### P4：自动化

实现 Workspace 初始化、检查和同步脚本，后续再增加 Hooks 和 Worktree 辅助工具。

### P5：真实项目验证

至少验证：

1. 单仓库简单任务。
2. 多 Task 并行开发。
3. 跨仓库 Feature。
4. Session 中途暂停和接力。
5. 两台电脑之间的 WIP Commit 和恢复。
6. Git 冲突和交接失败恢复。

---

## 15. 基线冻结原则

本 Design Baseline 是 v0.1 正式规范的设计依据。

后续文档应遵守：

- 不擅自改变已确认的层级和状态定义。
- 不重复发明同一概念的不同名称。
- 不引入与现有原则冲突的自动化行为。
- 发现设计缺口时先记录，再讨论是否修改基线。
- 任何影响架构的变更都应有明确的版本记录。

### v0.1 最终验收目标

一个开发者可以在一个产品的多个独立 Git 仓库中，使用不同 AI 工具和多个 Session 完成研发，并能够通过 Git 与 Markdown 在不同电脑之间安全接力，不依赖原 Session 的聊天记录。
