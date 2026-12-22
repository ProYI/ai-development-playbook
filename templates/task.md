# 模板：task.md（任务文件）

<!--
使用说明：
1. 复制到 features/[<group>/...]FEATURE-NNN-<slug>/tasks/TASK-NNN.md；Subtask 不单独建文件，记录在本文内。
2. 状态取值与转换规则唯一依据 standards/task-management.md §3，不得自造状态。
3. Owner 为当前认领本 Task 的 Session ID，临时归属。
-->

# TASK-NNN 任务标题（示例：实现登录 API）

## 1. 基本信息【必填】

- **Task ID**: TASK-001
- **Feature**: FEATURE-001
- **Repository**: 【必填】workspace.yaml 中的仓库名，如 backend-user（跨仓库工作应拆分为每仓库一个 Task 或用 Subtask 区分）
- **Status**: TODO / READY / IN_PROGRESS / BLOCKED / REVIEW / DONE / CANCELLED
- **Owner**: 当前认领的 Session ID（如 SESSION-20261118-001），未认领时为空。Transfer 期间可写 `pending-transfer`（**去向占位，不是执行者**）；已Push B作废按原Session真实状态合法释放；无B PREPARING放弃保持原合法Owner（handoff.md H-04/H-14）
- **Depends On**: 依赖的 Task ID 列表（同 Feature 内，无依赖填“无”）
- **优先级**【可选】: high / medium / low
- **创建日期**: YYYY-MM-DD
- **Last Updated**: YYYY-MM-DD HH:mm

## 2. 任务描述【必填】

- 目标与交付内容；关联的验收标准编号（引用 requirement.md 的 AC-N，不复制验收标准原文，避免两处维护同一事实）。

## 3. Subtasks【可选】

> 新增 Subtask 必须记录来源、原因和影响（standards/task-management.md 规则 T-11）；影响需求范围/架构/验收标准时需用户确认。

| ID | 描述 | Repository | 状态 | 执行 Session | 备注 |
|---|---|---|---|---|---|
| TASK-001-S1 | 示例：数据库用户表查询 | backend-user | IN_PROGRESS | SESSION-20261118-001 | |

## 4. 完成条件【必填】

> DONE 判定见 standards/task-management.md 规则 T-14（三项缺一不可）：实现与自测完成 + 必要验收测试 PASS（NOT RUN/BLOCKED/FAIL 不得视为 PASS，豁免须用户批准并记录 decisions.md）+ Review 通过（M/L 正式 Review；S 级轻量自检记录于 §6）。Push 状态独立如实记录（见 §4.1），不是 DONE 前置，但 Delivery 前必须处理完毕。

- [ ] 实现与自测完成，测试状态如实记录（见 §5）
- [ ] 所有适用且必要的验收测试 PASS（对应 requirement.md 的 AC）
- [ ] Review 通过：M/L = review 记录文件路径；S = §6 自检表完成

### 4.1 Push 状态【必填（有代码提交时）】

| Repository | Branch | Commit | Push Status |
|---|---|---|---|

> 如实记录 pushed / not-pushed / failed；未推送的 DONE Task 在 Delivery 前必须推送或由用户明确决策处理方式。

## 5. 测试状态【必填】

> 状态集合唯一定义见 standards/task-management.md §5.1，不得自造：PASS（实际执行且通过）/ FAIL（实际执行但失败）/ NOT RUN（未执行）/ BLOCKED（因环境、依赖或外部条件无法执行）。AI 不得将 NOT RUN 或 BLOCKED 记为 PASS。

| 测试项 | 状态 | 证据（命令/输出摘要） |
|---|---|---|

## 6. 验收结果【必填（Task 完成时）】

> DONE 前置见 standards/task-management.md 规则 T-14：必要验收测试必须 PASS（NOT RUN / BLOCKED / FAIL 不得视为 PASS，豁免须用户批准并记录 decisions.md）；M/L 复杂度需正式 Review 记录，S 复杂度允许轻量自检（记录于下表）。

- **正式 Review 引用**【M/L 必填】: REVIEW-TASK-NNN-m 文件路径
- **S 级轻量自检**【S 必填】:

| 自检项 | 结果 | 说明 |
|---|---|---|
| 变更与需求一致 | pass / fail | |
| 必要验收测试 PASS | pass / fail | 引用 §5 测试表 |

## 7. 状态变更记录【必填】

| 日期 | 状态 | 操作者（Session ID / 用户） | 说明 |
|---|---|---|---|
| YYYY-MM-DD | READY | 用户 | 依赖确认 |

## 8. 问题与备注【可选】

- 开发中发现的 Task 内问题直接记录于此；Task 外问题登记 issues.md（standards/exception.md）。
- 接管路径按原 Session 状态（standards/task-management.md T-15.2）：CLOSED→normal-reclaim（常规认领，T-15.3）；TRANSFERRED→只能 Resume（handoff.md §5）；**TRANSFERRED 且最近 Transfer 已标注 `- 作废: CANCELLED`→`transfer-cancel-reclaim`（T-16 / H-14）**；ACTIVE/PAUSED→禁止；不存在/无法确认→停止请求用户。三条路径不得互相替代。
- 认领登记示例（恢复性认领）：`transfer-cancel-reclaim（原 Session=SESSION-…，被作废 Transfer=TRANSFER-001，授权：decisions.md EXC-…）`。Task 状态不变。

## 9. 认领确认观察（T-17）

> 本地ACTIVE/Owner只是候选；全部专属前置、具体授权、普通Push和独立fresh确认之后才有执行权限。确认不是新状态。认领C不使用SELF；承载C自身的记录写NOT RUN，真实SHA通过Git唯一message/外部凭证定位，不循环提交。

| 观测时间 | 来源路径/原Session/Transfer | 权威remote/branch | 父tip | 实际认领C | 当前tip/Owner/执行环境核对 | 专属前置 | 证据 |
|---|---|---|---|---|---|---|---|
| YYYY-MM-DD HH:mm | new / normal-reclaim / resume / transfer-cancel-reclaim | 明确配置 | 实际完整SHA | NOT RUN（提交后从Git定位） | NOT RUN（不能由旧PASS推断） | NOT RUN | 只读校验/授权记录 |

未经确认候选不允许开工；失败保留修改，按T-17复验同一真实C，不复制身份/复活旧Session/重放旧认领。
