# 模板：review.md（审查报告）

<!--
使用说明：
1. 文件名必须包含完整 Review ID（含轮次编号，不得覆盖历史）：
   REVIEW-TASK-001-1.md、REVIEW-TASK-001-2.md …… 同一 Task 多轮整改后重新发起 Review 时
   新建文件、轮次递增，旧轮次文件保留不删不改（standards/git-workflow.md 规则 G-07）。
2. Review 结论与 Task 状态的关系：
   - Review PASS 只表示 Review 通过。Task 进入 DONE 必须同时满足 standards/task-management.md
     规则 T-14 的全部条件（实现与自测完成、必要验收测试 PASS、Review 通过）。
   - Review CHANGES_REQUESTED → Task 回 IN_PROGRESS，整改后重新发起 Review（轮次递增）。
   - Review 结论不能替代必要验收测试证据。
3. 审查依据是 requirement.md 的验收标准与 design.md，不得擅自改用新标准。
4. 本模板仅适用于 M / L 复杂度的正式 Review；S 复杂度允许轻量自检，
   自检记录于 Task 文件（templates/task.md §6），不强制创建本文件（standards/workflow.md 规则 W-09）。
-->

# REVIEW: TASK-NNN

## 1. 基本信息【必填】

- **Review ID**: REVIEW-TASK-001-1（同 Task 多轮审查后缀递增）
- **Task**: TASK-001
- **Feature**: FEATURE-001
- **审查者**: Session ID / 用户
- **日期**: YYYY-MM-DD
- **审查对象**: 仓库 + Branch + Commit SHA【必填】（如 backend-user @ feature/FEATURE-001-login @ abc1234）

## 2. 审查清单【必填】

| 检查项 | 结果 | 说明 |
|---|---|---|
| 代码与 design.md 一致 | pass / fail / n/a | |
| 逐条满足验收标准（引用 AC 编号） | pass / fail / n/a | 逐条核对 requirement.md 的 AC |
| 跨仓库契约符合 contracts/ | pass / fail / n/a | 跨仓库 Task 必查 |
| 测试状态真实且已记录 | pass / fail / n/a | NOT RUN 不得视为 PASS |
| 无范围外改动（无擅自扩大需求） | pass / fail / n/a | |
| 无隐瞒的 Issue / Hotfix 记录 | pass / fail / n/a | standards/exception.md 规则 E-03 |

## 3. 发现的问题【必填】

| 编号 | 严重程度 | 描述 | 整改要求 |
|---|---|---|---|
| R-1 | blocker / major / minor | | |

## 4. 结论【必填】

- **结论**: PASS / CHANGES_REQUESTED
- **后续动作**:
  - PASS → 仅表示 Review 通过；Task 进入 DONE 还须同时满足 standards/task-management.md 规则 T-14 的全部条件（必要验收测试 PASS 等），**Review 不能替代必要验收测试**。
  - CHANGES_REQUESTED → Task 状态回 IN_PROGRESS；整改完成后重新发起 Review（Review ID 后缀递增）

## 5. 审查者确认【必填】

- 签名（Session ID 或用户）与日期。
- 结论为 PASS 时，本文件是 Task 进入 DONE 的依据之一。
