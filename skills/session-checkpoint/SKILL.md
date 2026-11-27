---
name: session-checkpoint
description: 在 Session 执行过程中保存阶段性进度快照——记录已完成/进行中/剩余事项、新增 Issue 与设计变化、刷新 Task/Subtask 状态与 Handoff，但不释放 Owner、不结束 Session、不自动 Commit/Push。工具无关。
---

# Skill: session-checkpoint

## 1. 触发条件

**使用本 Skill 当**：
- 开发到达重要节点（完成一个 Subtask、接近上下文上限、Transfer 前必做，规则 S-06）。
- 用户要求“保存进度 / 记录现场”。
- 即将执行 `session-transfer` 或 `session-close` 前需要先固化现场。

**不使用本 Skill 当**：
- 要正常结束 Session → 用 `session-close`（Close 会做最终检查点 + 释放 Owner）。
- 要跨电脑移交 → 用 `session-transfer`（Transfer 内部包含 Checkpoint 式的现场保存）。
- 只是想汇报一句进度、无需落盘 → 直接回复即可。

**是否需要用户发起**：可由用户指示，也可由 Agent 在重要节点主动执行（规则 S-06 要求 Transfer 前、接近上下文上限前、完成 Subtask 后必须 Checkpoint）。

**前置状态**：本 Session 状态 ACTIVE，已认领 Task。

## 2. 输入与上下文

**必须读取**：
- 本 Session 记录 `sessions/SESSION-ID.md`（已有 Checkpoint 历史，避免覆盖）。
- 当前 Task 文件（Subtask 状态、测试状态、Push 状态）。
- 最近 `handoff.md`（刷新前的基础）。

**按需读取**：
- `issues.md` / `decisions.md`（本次产生的新问题）。
- 相关仓库 Git 现场（当前分支、未提交变更）。

**需要检查的 Git 状态**：目标仓库当前分支、工作区变更（如实记录，不清理）。

**不需要**：读取全部仓库或完整 Git 历史。

## 3. 执行步骤

1. **汇总已完成工作**：列出本次 Session 自上一 Checkpoint 起完成的 Subtask / 代码变更。
2. **记录当前进行中**：明确正在做、尚未完成的项。
3. **记录剩余事项**：下一步计划、待办 Subtask。
4. **登记新增问题**：新增 Issue / Hotfix / 设计变化，记录来源、原因、影响（规则 E-03）；影响需求/架构/验收的须请求用户确认（规则 E-02）。
5. **更新 Task/Subtask 状态**：如实更新 Subtask 状态、测试状态表（§5）、Push 状态表（§4.1），状态变更登记到 Task 变更记录（规则 T-07）。
6. **追加 Session Checkpoint**：按 `templates/session.md` §3 追加一个 CP-N（日期、进度、已完成、未完成、问题、发现、风险、下一步），**不覆盖**之前的关键进度记录（保留历史）。
7. **刷新 Handoff 快照**：更新 `handoff.md` §1 当前现场快照（进度摘要、Git Snapshot 的 Branch/Commit/Push Status、Working Tree、测试状态、问题与风险、下一步）。**Git Snapshot 的 product-docs 行必须写 `PENDING`**（Checkpoint 不是 Transfer 完成态，不得写 `SELF`；代码仓库行仍写完整 40 位 SHA，见 handoff.md 规则 H-13）。
8. **一致性自检**：核对 Session 记录 / Task 状态 / Handoff / Git 现场是否一致，不一致则修正并留痕。

## 4. 输出要求

**落盘**：
- `sessions/SESSION-ID.md`：追加 CP-N（不覆盖历史）。
- `tasks/TASK-NNN.md`：Subtask/测试/Push 状态、变更记录。
- `handoff.md`：§1 当前现场快照刷新。
- `issues.md` / `progress.md`：新问题与关键事件。

**汇报**：本 Checkpoint 摘要（已完成/进行中/剩余/问题/风险/下一步）。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| Task 状态与实际不符 | 以 Git + Handoff 为事实来源修正，留痕 |
| 工作区有未提交修改 | 如实记录于 Handoff Working Tree，不擅自清理（规则 S-07） |
| 发现影响需求/架构的问题 | 登记 Issue + Decision，请求用户确认（规则 E-02），不擅自扩大 |
| Git 远端与本地分叉 | 报告分叉，停止相关操作，交用户处理（规则 G-05） |

## 6. 完成条件

全部满足：
1. Session 记录已追加 CP-N，历史 Checkpoint 保留未被覆盖。
2. Task/Subtask 状态、测试状态、Push 状态已如实更新。
3. Handoff §1 快照已刷新且与 Git 现场一致。
4. 新增问题已登记（来源/原因/影响）。
5. 一致性自检通过。

**Checkpoint ≠ Close**：本 Skill 完成后 Session 仍为 ACTIVE，Owner 不释放，不自动 Commit/Push/Merge。

## 7. 禁止行为

- 不得释放 Task Owner（那是 `session-close` 的职责）。
- 不得将 Session 标记 CLOSED 或 TRANSFERRED。
- 不得自动 Commit / Push / Merge（规则 S-07）。
- 不得清理未提交修改。
- 不得覆盖之前的关键进度记录（保留历史）。
- 不得将未执行测试标记为 PASS（规则 G-09）。
- 不得隐瞒新增 Issue / Hotfix / 设计变化（规则 E-03）。

## 8. 与其他 Skill 的关系

- 前置：`session-start`。
- 后续可接：`task-execution`（继续开发）、`session-transfer`（移交）、`session-close`（结束）。
- Transfer 与 Close 内部都包含 Checkpoint 式现场固化，但语义不同。

### Batch4C 证据一致性

按task-management T-17核对本Session的认领C与当前所有权，UNKNOWN不得当PASS；Checkpoint区分本地记录、真实Commit、远端包含和独立可见，Review核查范围/安全/副作用/复现证据。记录这些事实不授予认领权限，不把Review PASS当DONE；不自动Commit/Push。
