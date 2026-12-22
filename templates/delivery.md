# 模板：delivery.md（交付与验收记录）

<!--
使用说明：
1. 复制到 features/[<group>/...]FEATURE-NNN-<slug>/delivery.md。
2. Feature 全部 Task 到 DONE（或明确取消）后填写；由用户最终验收。
3. 验收结果必须如实：未执行 = NOT RUN，不得记为 PASS（standards/exception.md 规则 E-01）。
-->

# FEATURE-NNN 交付记录

## 1. 基本信息【必填】

- **Feature ID**: FEATURE-001
- **交付日期**: YYYY-MM-DD
- **交付状态**: DELIVERED / PARTIALLY_DELIVERED / REJECTED
- **涉及仓库与最终 Commit**【必填】:

| Repository | Branch | 最终 Commit | 是否已合并主分支 |
|---|---|---|---|
| backend-user | feature/FEATURE-001-login | abc1234 | 是 / 否（由用户决策） |

## 2. 交付内容【必填】

- 实现的功能范围（引用 requirement.md §3，不复制原文）。
- 完成的 Task 列表及状态汇总：

| Task | 状态 | Review / 自检引用 |
|---|---|---|
| TASK-001 | DONE | REVIEW-TASK-001-1（M/L 正式 Review）或 Task 文件 §6 自检记录（S 级） |

- 取消/未完成的 Task 及原因（如实列出，不得隐藏）。

## 3. 验收结果【必填】

> 逐条核对 requirement.md 的验收标准；结论由用户确认。

| AC 编号 | 验收标准摘要 | 验收结果 | 证据 |
|---|---|---|---|
| AC-1 | | PASS / FAIL / NOT RUN / BLOCKED | 测试命令/输出/演示记录 |

- **验收结论**: 通过 / 不通过
- **验收人**: 用户
- **验收日期**: YYYY-MM-DD

## 4. 未解决问题【必填】

> 没有未解决问题时明确写“无”；有则逐条列出并引用 issues.md 条目。

| 问题 | 状态 | 后续处理 |
|---|---|---|
| ISSUE-003 | open | 计划在 FEATURE-00X 处理 |

## 5. 已知缺陷与风险【可选】

- 交付时已知的缺陷、绕过方案、技术债。

## 6. 归档信息【必填】

- 文档与代码的最终对应关系（handoff.md 最后快照引用）。
- Feature 归档时间与操作者。
