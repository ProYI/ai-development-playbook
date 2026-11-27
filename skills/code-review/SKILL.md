---
name: code-review
description: 对 Task 或 Feature 实施结果进行独立审查——读取需求/设计/验收标准/实际变更、检查代码差异与功能正确性、异常处理、边界条件、安全性/兼容性/性能、必要测试，输出 Review 结果与问题清单。M/L 复杂度创建独立 Review 文件（含轮次，不覆盖历史）；S 级执行轻量自检记录于 Task。Review PASS 只表示 Review 通过，Task 进入 DONE 须同时满足 T-14 全部条件。工具无关。
---

# Skill: code-review

## 1. 触发条件

**使用本 Skill 当**：
- Task 进入 REVIEW 状态，需要对实现进行审查。
- 用户要求对某个 Task / Feature 的变更做独立审查。
- 多 Task 完成后做 Feature 级集成审查。

**不使用本 Skill 当**：
- Task 尚未实现完成（仍在 IN_PROGRESS）→ 先用 `task-execution`。
- 只是日常代码浏览、无审查目的 → 不需要本 Skill。

**是否需要用户发起**：可由用户指示，也可由 `task-execution` 在 Task 推入 REVIEW 时自动发起。

**前置状态**：Task 状态 REVIEW（M/L）；S 级 Task 完成自测后做轻量自检。

## 2. 输入与上下文

**必须读取**：
- `requirement.md`（验收标准 AC-N，审查依据，不得改用新标准）。
- `design.md` 与 `contracts/`（技术方案与接口契约）。
- 目标 Task 文件（Repository、Branch、Commit、完成条件、测试状态）。
- 实际代码差异（`git diff`，基于审查对象 SHA）。

**按需读取**：
- `issues.md` / `decisions.md`（已知问题与决策）。
- 相关仓库的测试输出。

**需要检查的 Git 状态**：审查对象仓库的 Branch、Commit SHA（Review 文件必填）。

**不需要**：读取全部仓库或无关 Feature。

## 3. 执行步骤

1. **确定审查对象**：Task ID、Repository、Branch、Commit SHA（M/L 正式 Review 必填）。
2. **读取审查依据**：requirement.md 的 AC、design.md、contracts/。
3. **检查代码差异**：基于实际 `git diff`（不得只阅读开发者总结），逐文件审查。
4. **检查功能正确性**：实现是否满足 AC；逻辑是否正确。
5. **检查异常处理与边界条件**：错误路径、空值、并发、超时等。
6. **检查安全性 / 兼容性 / 性能风险**：注入、权限、跨仓库契约兼容、明显性能问题。
7. **检查必要测试**：测试是否覆盖 AC；测试状态是否如实（PASS/FAIL/NOT RUN/BLOCKED）。**NOT RUN/BLOCKED/FAIL 不得视为 PASS**（规则 G-09）。
8. **记录问题**：按 `templates/review.md` §3 记录问题编号、严重程度（blocker/major/minor）、文件位置、修复建议。
9. **输出结论**：
   - **PASS**：仅表示 Review 通过。Task 进入 DONE 还须同时满足 `task-management.md` 规则 T-14 全部条件（必要验收测试 PASS 等）。**Review 不能替代必要验收测试证据。**
   - **CHANGES_REQUESTED**：Task 回 IN_PROGRESS，整改项记录于 Review 文件，整改后重新发起 Review（轮次递增，新文件）。
10. **落盘 Review 文件**（M/L）：`reviews/REVIEW-TASK-NNN-m.md`（文件名含完整 Review ID，每轮独立保存，历史不覆盖）。**S 级**：不强制创建独立文件，自检结果记录于 Task 文件 §6 自检表。

## 4. 输出要求

**落盘**：
- M/L：`reviews/REVIEW-TASK-NNN-m.md`（按 `templates/review.md`：审查对象 SHA、逐项检查清单、问题表、结论、审查者确认）。
- S：Task 文件 §6 自检表（检查项与结论）。
- Task 文件：状态联动（PASS→待 T-14 其他条件满足才 DONE；CHANGES_REQUESTED→回 IN_PROGRESS）。

**汇报**：结论、问题清单（严重程度/位置/建议）、测试状态核实结果、Task 状态联动。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| 审查对象 SHA 缺失 / 分支不存在 | 停止，报告 |
| 验收标准不明确 | 报告，请用户澄清（不得擅自改用新标准） |
| 测试未执行 / 未通过 | 记录 NOT RUN/FAIL，不得 PASS；Task 不得 DONE |
| 发现范围外改动 | 记录问题，请求用户确认（规则 E-01） |
| 发现隐瞒的 Issue / Hotfix | 记录并报告（规则 E-03） |
| 代码与 design/contracts 不一致 | 记录 major/blocker，CHANGES_REQUESTED |

## 6. 完成条件

全部满足：
1. 审查基于实际代码差异（非仅总结）。
2. 逐条 AC 已核对并记录结果。
3. 测试状态已核实（如实，未绕过）。
4. 问题清单完整（含严重程度/位置/建议）。
5. 结论明确（PASS / CHANGES_REQUESTED）。
6. Review 文件落盘（M/L，文件名含轮次）或 Task §6 自检表完成（S）。

**Review PASS ≠ Task DONE**（规则 T-14、G-07）。

## 7. 禁止行为

- 不得只阅读开发者总结而不看实际 diff。
- 不得把未验证的行为描述为已验证。
- 不得将 NOT RUN/BLOCKED/FAIL 视为 PASS（规则 G-09）。
- 不得以 Review PASS 直接将 Task 标 DONE（须满足 T-14 全部条件）。
- 不得擅自修改需求或验收标准作为审查依据（规则 E-01）。
- 不得覆盖历史 Review 文件（每轮独立，文件名含轮次）。
- 不得隐瞒发现的问题（规则 E-03）。

## 8. 与其他 Skill 的关系

- 由 `task-execution` 在 Task 推入 REVIEW 时发起。
- PASS 后 Task 满足 T-14 其他条件才 DONE；CHANGES_REQUESTED 回 `task-execution` 整改。
- Feature 级 Delivery 汇总各 Task 的 Review 结论。

### Batch4C 证据一致性

按task-management T-17核对本Session的认领C与当前所有权，UNKNOWN不得当PASS；Checkpoint区分本地记录、真实Commit、远端包含和独立可见，Review核查范围/安全/副作用/复现证据。记录这些事实不授予认领权限，不把Review PASS当DONE；不自动Commit/Push。
