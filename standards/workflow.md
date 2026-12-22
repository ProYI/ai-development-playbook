# Workflow — 研发流程规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`（术语与 ID 格式的唯一索引）

---

## 1. 目的与适用范围

**目的**：定义从需求进入到交付归档的完整研发阶段、每阶段的入口条件、产物和流转条件，使任何 AI 编码工具或人工执行者都能按同一流程工作。

**适用范围**：

- 适用于产品级 Feature 的完整研发过程。
- 单个小改动可按 §4 复杂度分级裁剪流程，但不得跳过 Delivery 记录。
- 不适用于与产品研发无关的日常操作（如纯文档整理）。

**不适用 / 暂不覆盖**：自动化发布、跨仓库事务性合并（见 Baseline §13）。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Workspace | 一个产品对应的工作空间，包含 product-docs 与多个代码仓库（见 `workspace-management.md`） |
| Feature | 一个完整业务需求或工程改造，对应 `features/[<group>/...]FEATURE-NNN-<slug>/` 目录（`<slug>` 必填，`FEATURE-NNN` 全产品唯一） |
| 阶段产物 | 每个阶段结束时必须存在、可供下一阶段直接使用的文件 |

ID 与日期格式统一见 `docs/glossary.md`。本规范不单独定义第二套 ID 规则。

**多阶段大需求收口约定（`features/` 目录组织）**：

- **单阶段需求**：直接落 `features/<topic>/FEATURE-NNN-<slug>/`（或单层 `features/FEATURE-NNN-<slug>/`）。
- **从头开始的多阶段大需求（统一收口）**：在需求主题目录 `features/<topic>/` 下直接存放跨阶段整体设计/路线图文档（如 `plan.md`、`design.md`、`adr/`），再按阶段与子步骤拆分 Feature 至 `features/<topic>/<stage>/FEATURE-NNN-<slug>/`（例如 `features/goodday/plan.md`、`features/goodday/design.md` 与 `features/goodday/s1/FEATURE-001-mvp/`）。
- **保留目录名边界**：`tasks/`、`sessions/`、`reviews/`、`contracts/` 仅用于 `FEATURE-NNN-<slug>/` 内部，不得作为外层分组目录名（`scripts/claim-check.py` 会机械拒绝）。

---

## 3. 阶段定义

通用流程六阶段：

| 阶段 | 名称 | 入口条件 | 主要产物 | 流转条件 |
|---|---|---|---|---|
| 1 | Requirement 需求分析 | 用户提出需求 | `requirement.md`（含验收标准） | 用户确认需求与验收标准 |
| 2 | Design 技术设计 | Requirement 完成 | `design.md`、`contracts/`（如跨仓库） | 用户确认技术方案 |
| 3 | Approval 方案确认 | Design 完成 | `decisions.md` 中的决策记录 | 用户明确批准 |
| 4 | Planning 任务规划 | Approval 完成 | `tasks/` 下的 Task 文件 | 所有 Task 状态明确，依赖无环 |
| 5 | Implementation 开发与验证 | 存在 READY Task | 代码提交、`sessions/` 记录、`handoff.md`、Issue/Hotfix 记录 | 全部 Task 到达 DONE |
| 6 | Delivery 交付与归档 | 全部 Task DONE（或明确取消） | `delivery.md` | 用户验收 |

**规则 W-01**：Approval 是 L 复杂度的强制阶段；M/S 复杂度可与 Requirement/Design 合并为一次确认，但必须在 `decisions.md` 留下确认记录。

**规则 W-02**：阶段产物必须落盘到 product-docs 仓库，不得只存在于聊天记录中。

**规则 W-03**：任何阶段发现影响需求范围、验收标准、架构或公共接口的问题，必须停止当前阶段流程，记录到 `issues.md`，并请求用户确认（见 `exception.md`）。

**规则 W-04**：验收标准一经用户确认，AI 不得修改；确需修改时按 `exception.md` 的人工审批流程处理。

---

## 4. 复杂度分级与流程裁剪

流程复杂度由任务性质决定，不由 AI 工具决定。执行者在 Requirement 阶段结束后标注复杂度（S/M/L），用户可纠正。

| 复杂度 | 判定标准 | 裁剪后流程 | 最低要求 |
|---|---|---|---|
| S | 单仓库、影响面小、方案明确 | 分析 → 修改 → 测试 → 交付 | 需求摘要 + 变更记录 + 测试状态 + 轻量自检结论 + delivery 记录 |
| M | 单仓库或轻度跨仓库、需要设计 | Requirement → Design → 任务拆分 → 开发 → Review → Delivery | 完整 requirement/design/tasks/review |
| L | 跨仓库、多 Task 并行、需要人工审批 | 完整六阶段 | 全部产物 + Feature Coordinator 参与 |

**规则 W-05**：跨仓库 Feature 一律至少 M 级，通常为 L 级。

**规则 W-06**：降级裁剪（如把 L 当 S 做）必须由用户批准，记录到 `decisions.md`。

---

## 5. 执行规则

**规则 W-07（阶段回退）**：后续阶段发现前面阶段的错误时，回到对应阶段修正文档，并在 `progress.md` 记录回退原因；不得在代码中悄悄绕过已确认的文档。

**规则 W-08（并行）**：L 级允许 Task 级并行，按 `collaboration.md` 的分工规则执行；同一核心文件串行修改。

**规则 W-09（Review 与 Delivery 的顺序，按复杂度分级）**：

- **S 级**：允许轻量自检，**不强制创建独立 Review 文件**；自检的检查项与结论记录于 Task 文件（模板 `templates/task.md` §6），delivery 记录引用该自检结论。
- **M / L 级**：执行正式 Review，使用 `templates/review.md`，每轮独立保存（文件名含完整 Review ID），历史不得覆盖。
- 所有复杂度：测试状态必须如实记录（`task-management.md` §5.1）；**所有适用且必要的验收测试必须 PASS 才能满足 DONE 条件**（规则 T-14）；Review 结论不能替代测试证据。
- 全部 Task DONE 后才能开始 Delivery；正式 Review 不通过时 Task 回到 IN_PROGRESS（状态机见 `task-management.md`）。
- 用户最终验收（Delivery）在任何复杂度下都由用户决定，AI 不得替代。

**规则 W-10（Session 承载）**：每个阶段的实际执行由 Session 承载，Session 生命周期按 `session-lifecycle.md` 管理；阶段流转不依赖 Session 存活。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| 需求在 Implementation 阶段变更 | 停止受影响 Task，更新 requirement.md（需用户确认），评估影响范围并记录 |
| 设计被发现不可行 | 记录 `issues.md` + `decisions.md`，回到 Design 阶段，用户重新确认 |
| 全部 Task 无法 DONE（长期 BLOCKED） | 按 `exception.md` 升级为 Blocker，由用户决定继续、裁剪或取消 |
| 验收不通过 | Delivery 标记不通过，未通过项生成新 Task 或 Issue，Feature 不归档 |

---

## 7. 与其他规范的关系

- 阶段中的任务认领与状态 → `task-management.md`
- 阶段中的 Session 执行与交接 → `session-lifecycle.md`、`handoff.md`
- Implementation 的 Git 操作 → `git-workflow.md`
- 仓库组织 → `workspace-management.md`
- 多 Session 分工 → `collaboration.md`
- 各类异常 → `exception.md`

---

## 8. 示例

**M 级流程示例（FEATURE-001 用户登录）**：

1. Requirement：写 `features/auth/FEATURE-001-login/requirement.md`，用户确认验收标准。
2. Design：写 `design.md`，确定 backend-user 与 frontend-web 两个仓库分工，跨仓库接口写入 `contracts/login-api.md`，用户确认。
3. Planning：创建 `tasks/TASK-001.md`（后端登录 API，Repository: backend-user）、`tasks/TASK-002.md`（前端登录页，Repository: frontend-web，依赖 TASK-001）。
4. Implementation：SESSION-20261118-001 认领 TASK-001 → 开发 → checkpoint 记录 → REVIEW → DONE；SESSION-20261118-002 接 TASK-002。
5. Delivery：写 `delivery.md`，逐条核对验收标准，用户验收通过，Feature 归档。

**S 级流程示例（修改按钮颜色）**：直接修改 + 测试 + 在对应 Feature 的 `issues.md` 或独立小 Feature 的 delivery 记录中登记变更与测试状态。
