---
name: task-execution
description: 执行已分配的 Task/Subtask——读取任务上下文、检查状态与依赖、修改代码、执行必要测试、登记新增问题、更新 Task/Subtask 与进度。工具无关。
---

# Skill: task-execution

## 1. 触发条件

**使用本 Skill 当**：
- 当前 Session 已通过 `session-start` 建立上下文并认领了一个 Task（Task 状态 IN_PROGRESS，Owner=本 Session）。
- 用户指示在本 Session 内执行某个已认领的 Task 或其 Subtask。

**不使用本 Skill 当**：
- Session 尚未建立上下文 → 先用 `session-start`。
- 需要跨电脑移交 → 用 `session-transfer`。
- 需要保存阶段进度而非完成 Task → 用 `session-checkpoint`。
- Task 已进入 REVIEW → 用 `code-review`。

**是否需要用户发起**：通常由用户指示“执行 TASK-NNN”；也可由 session-start 认领后自然进入。

**前置状态**：Task 状态为 IN_PROGRESS 且 Owner=本 Session（`task-management.md` 规则 T-09 认领条件已满足）。

## 2. 输入与上下文

**必须读取**（按需，不扫描全部历史）：
- 目标 Task 文件 `features/[<group>/...]FEATURE-NNN-<slug>/tasks/TASK-NNN.md`（范围、Repository、Depends On、完成条件）。
- `requirement.md` 的相关 AC（引用编号，不复制原文）。
- `design.md` 与 `contracts/` 中与本 Task 相关的部分。
- 最近 `handoff.md`（如存在，核对 Git 现场）。
- `issues.md`（与本 Task 相关的未解决问题）。

**可选读取**：
- 其他 Task 文件（仅当有依赖关系时）。
- 目标仓库的现有代码、AGENTS.md、编码规范。

**需要检查的 Git 状态**：
- 目标仓库当前分支是否为对应 Feature 分支（`feature/FEATURE-NNN-<slug>`，`git-workflow.md` 规则 G-01）。
- 工作区是否干净；不干净时按规则 G-08 识别既有修改归属，不得混杂。

**不需要**：读取所有仓库、所有 Session、完整 Git log。

## 3. 执行步骤

1. **fresh确认执行权限**：按task-management T-17读取认领C及唯一权威remote/branch，调用`claim-check.py verify`核对当前Owner/ACTIVE Session/Feature/Task/执行环境；无C时只允许唯一精确subject定位，不回退HEAD。脚本PASS只表示机械证据，还须完整路径前置/授权；拒绝/UNKNOWN/离线ACTIVE不能开工或跨机复用原身份。工作期间已有本Session合法修改如实保留，不要求清理它们。然后**核对认领合法性**：确认 Task 状态=IN_PROGRESS、Owner=本 Session、依赖 Task 已 DONE（或已在 Handoff 记录）。不满足则停止（规则 T-09）。
2. **明确本次范围**：从 Task 文件读取目标 Subtask；明确本次执行哪些 Subtask，不超出 Task 范围。
3. **检查 Git 现场**：确认分支正确、工作区状态已知。发现用户未提交的既有修改 → 报告并请用户确认归属（规则 G-08），不混杂提交。
4. **制定实施计划**：列出本次将修改的文件与预期变更，向用户简述（可选确认）。
5. **修改代码**：按 design.md / contracts 实现。跨仓库接口变更必须先改 product-docs 契约再改实现（规则 G-11），且契约变更影响公共接口须用户确认（规则 E-01）。如需 WIP Commit 暂存未完成工作，必须遵循规则 G-13（归属检查：`git status`+`git diff`+`git diff --cached`，只显式暂存本 Session 文件，不得 `git add -A`，发现来源不明修改停止请求用户）。
6. **执行必要测试**：运行与本次 AC 相关的测试。测试状态如实记录（PASS/FAIL/NOT RUN/BLOCKED，`task-management.md` §5.1）。
7. **登记新增问题**：
   - Task 范围内问题：直接修复并记录于 Task 文件。
   - Task 外紧急问题：登记 Issue + 创建 HOTFIX Task（`exception.md` 规则 E-05），不得夹带在当前提交中静默完成。
   - 影响需求/架构/验收的问题：记录 Issue 并请求用户确认（规则 E-02），不得擅自扩大范围。
8. **更新 Task/Subtask**：更新 Subtask 状态、Task 文件的测试状态表、Push 状态表（§4.1）、变更记录。
9. **Checkpoint 或推进 Review**：
   - 未完成全部 Subtask → 用 `session-checkpoint` 保存进度。
   - 实现 + 自测完成、必要测试 PASS → 将 Task 推入 REVIEW（状态 IN_PROGRESS→REVIEW），发起 `code-review`（M/L 正式；S 自检，`workflow.md` 规则 W-09）。
10. **汇报**：输出本次完成项、未完成项、新增 Issue、测试状态、下一步。

## 4. 输出要求

**落盘**：
- 代码变更（目标仓库，Feature 分支）。
- Task 文件：Subtask 状态、测试状态表（§5）、Push 状态表（§4.1）、变更记录（§7）。
- `progress.md`：关键事件。
- `issues.md`：新增问题（来源、原因、影响，规则 E-03）。

**汇报**：完成项、未完成项、测试状态（如实）、未解决问题、是否进入 REVIEW。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| Task 不可认领（状态/Owner 不符） | 停止，报告原因 |
| 目标分支不存在 | 报告，请用户确认是否创建（不擅自切换用户分支） |
| 工作区有用户未提交修改 | 报告归属，请用户确认，不混杂提交（规则 G-08） |
| 依赖 Task 未完成 | 停止执行，报告依赖未满足 |
| 测试失败 | 记录 FAIL，不标记 PASS；修复或登记 Issue |
| 测试无法执行（环境/依赖） | 记录 BLOCKED，报告原因，不得视为 PASS |
| 发现需改设计/契约 | 停止相关实现，记录 Issue + Decision，请求用户确认（规则 E-02） |
| 顺手发现 Task 外问题 | 登记 Issue，不混入当前 Task 提交（规则 E-05） |

## 6. 完成条件

本 Skill 的“完成”指**本次执行范围内的 Subtask 已完成并记录**，不等于 Task DONE。Task DONE 须满足 `task-management.md` 规则 T-14 全部条件：
1. 实现与自测完成，测试状态如实记录。
2. **所有适用且必要的验收测试 PASS**（NOT RUN/BLOCKED/FAIL 不得视为 PASS；豁免须用户批准并记录 decisions.md）。
3. Review 通过（M/L 正式 Review；S 自检记录于 Task §6）。

**Review 结论不能替代测试证据**。Push 状态独立记录，不是 DONE 前置，但 Delivery 前必须处理。

本 Skill 完成条件（本次范围）：
- 计划的 Subtask 已实现并测试（状态如实）。
- Task 文件 / progress / issues 已更新。
- 未完成项与问题已如实汇报，未隐瞒。

## 7. 禁止行为

- 不得擅自扩大 Task 范围或修改验收标准（规则 E-01）。
- 不得将顺手发现的问题混入当前 Task（除非用户批准）。
- 不得把未运行的测试标记为 PASS（规则 G-09、E-01）。
- 不得把 WIP Commit 当作任务完成（规则 G-04）。
- 不得将未完成任务标记为 DONE。
- 不得擅自修改已确认的设计 / 接口契约（规则 E-01）——发现需改时先记录请求确认。
- 不得覆盖用户本地修改、不得自动 reset --hard / force push / merge 主分支（规则 G-05）。
- 不得隐瞒新增 Issue、Hotfix 或设计变化（规则 E-03）。

## 8. 与其他 Skill 的关系

- 前置：`session-start`（认领）。
- 执行中：`session-checkpoint`（保存进度）、`session-transfer`（跨电脑移交）。
- 完成后：`code-review`（M/L）、`session-close`（结束 Session）。
