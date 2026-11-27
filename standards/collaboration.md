# Collaboration — 多 Session 协作规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §7
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义多个 AI Session（可来自不同 AI 编码工具）如何分工、并行、汇总进度和处理冲突，包括轻量 Feature Coordinator 的职责。

**适用范围**：一个 Feature 内的多 Task 并行开发；跨 Session 接力按 `handoff.md` 执行。

**边界**：v0.1 不实现自动 Session 调度、并发认领锁；遵规认领者的互斥按T-17普通Push/独立确认；真实双写和例外冲突仍人工裁决。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Feature Coordinator | 轻量协调者，可由用户本人或一个临时 AI Session 担任；负责 Feature 整体推进，不是常驻服务 |
| 并行单元 | 不同模块 / 不同文件 / 不同仓库 |
| 串行单元 | 同一核心文件 |

---

## 3. Coordinator 职责

1. 维护 Feature 整体状态（在 `progress.md` 汇总）。
2. 分配和调整 Task（Task Owner 指派，见 `task-management.md` 规则 T-10）。
3. 汇总各 Session 进度（读取各 Session 记录与 Handoff）。
4. 处理跨 Task 依赖和冲突。
5. 更新 Feature 级设计和交付状态。

**规则 C-01**：Coordinator 是 AI Session 时，只做协调与文档更新，不直接改代码仓库；涉及需求/验收/架构的调整必须请示用户。

**规则 C-02**：Coordinator 变更 Task 分配必须记录到 Task 文件的变更记录，注明操作者。

---

## 4. 并行与分工规则

**规则 C-03**：不同模块、不同文件可以并行。
**规则 C-04**：公共接口（`contracts/`）必须先约定、再分工；契约变更流程见 `git-workflow.md` 规则 G-11。
**规则 C-05**：同一核心文件尽量串行修改；需要并行时使用独立分支或 Git Worktree。
**规则 C-06**：不建议多个 Session 共用同一个 Git 工作区。
**规则 C-07**：每个 Session 独占自己的 Session 记录（见 `session-lifecycle.md` 规则 S-02）；每个 Task 独立文件（见 `task-management.md` 规则 T-03）。

---

## 5. 冲突处理

| 冲突 | 处理 |
|---|---|
| 并发认领同一 Task | 按T-17：完整确认的获胜方可继续，失败/未知方停止；真实双写或记录冲突停止并报告用户 |
| 两个 Session 修改同一文件（不同分支） | 合并冲突由用户或指定单一 Session 解决；解决后必须 Review |
| 接口契约与实现不一致 | 以 `contracts/` 为准，实现方修正；契约本身错误时走用户审批 |
| 双电脑同时写同一仓库 | Transfer 协议（`handoff.md`）保证单一 Owner；发现双重写入立即停止并报告 |

**规则 C-08**：认领互斥的唯一权威为task-management T-17（决策B追加增强，冻结Baseline §13不改写）：先完整preflight，同一权威branch普通Push竞争，再独立回读当前Owner/Session/执行环境。只有完整确认的获胜方继续，失败/未知方STOP且不开工；真实双写、身份/版本异常仍停止报告人工裁决。不新增锁服务，也不以Owner字段或Push退出0代替权限。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| 某 Session 长期无响应 | Coordinator 检查其最后 Checkpoint 与 Git 现场；必要时由用户指派新 Session 接管（走 Resume/重新认领） |
| 进度汇总与实际不符 | 以 Git 提交 + Handoff 为事实来源修正（Baseline：Git 是代码事实来源） |
| Coordinator 与执行 Session 角色冲突 | 同一 Session 不得既是 Coordinator 又执行同一 Feature 的 Task |

---

## 7. 与其他规范的关系

- Task 分配与认领 → `task-management.md`
- Session 记录与状态 → `session-lifecycle.md`
- 跨电脑接力 → `handoff.md`
- 并行分支策略 → `git-workflow.md`

---

## 8. 示例

**FEATURE-001 三 Session 分工**：

- SESSION-20261118-001 → TASK-001（backend-user，登录 API）
- SESSION-20261118-002 → TASK-002（frontend-web，登录页，依赖 TASK-001 契约先行）
- 用户担任 Coordinator：先确认 `contracts/login-api.md`，再批准两个 Session 开工；每日读取 progress.md 汇总。

流程：契约确认（C-04）→ 并行开发（C-03）→ TASK-002 集成时发现 token 字段命名不一致 → 以契约为准修正实现 → 汇总进 delivery.md。
