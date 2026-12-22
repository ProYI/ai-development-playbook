# 模板：session.md（Session 记录）

<!--
使用说明：
1. 复制到 features/[<group>/...]FEATURE-NNN-<slug>/sessions/SESSION-YYYYMMDD-NNN.md。
2. 创建前必须检查 sessions/ 目录已有记录，保证 Session ID 同一产品内唯一
   （standards/session-lifecycle.md 规则 S-01），不得只依赖时间戳。
3. 每个 Session 独占本文件，不得修改其他 Session 的记录（规则 S-02）。
4. Session 状态与 Task 状态、Transfer 状态是三套不同的状态，不得混用。
-->

# SESSION-YYYYMMDD-NNN

## 1. 基本信息【必填】

- **Session ID**: SESSION-20261118-001
- **Feature**: FEATURE-001
- **Current Task**: TASK-001
- **Owner（执行环境）**: 【必填】AI 工具名 + 电脑标识，如 Claude Code @ PC-Company
- **Status**: ACTIVE / PAUSED / BLOCKED / TRANSFERRED / CLOSED（唯一定义见 standards/session-lifecycle.md §3）
- **Started**: YYYY-MM-DD HH:mm
- **Last Updated**: YYYY-MM-DD HH:mm
- **Coordinator**【可选】: 用户 / 协调 Session ID（standards/collaboration.md）

## 2. 启动检查【必填】

- [ ] 已读取 requirement.md / design.md / 目标 Task 文件
- [ ] Task 可认领（READY；或 IN_PROGRESS/BLOCKED 且 Owner 已释放——按原 Session 状态判定接管路径：CLOSED→normal-reclaim 常规认领；TRANSFERRED→必须 Resume；TRANSFERRED 且最近 Transfer 已作废→transfer-cancel-reclaim；ACTIVE/PAUSED→禁止；不存在/无法确认→停止请求用户，见 standards/task-management.md 规则 T-15 / T-16）
- [ ] 已读取最近 handoff.md（如存在）
- [ ] 已检查相关 Git 仓库现场（分支 / 工作区 / 未提交修改）

## 3. Checkpoints【必填（至少一个）】

> 重要节点必须记录（standards/session-lifecycle.md 规则 S-06：Transfer 前、接近上下文上限前、完成一个 Subtask 后）。

### CP-1 YYYY-MM-DD HH:mm

- **进度**: 当前进行到哪一步
- **已完成**: 列表
- **未完成**: 列表
- **问题**: 无 / 描述
- **发现**: 重要发现（含来源与影响，standards/exception.md 规则 E-03）
- **风险**: 描述
- **下一步**: 计划

### CP-2 …（按需追加）

## 4. 执行摘要【必填（Close/Transfer 时）】

- 修改的文件与仓库、提交 SHA 列表、未提交内容说明。

## 5. 结束记录【必填】

- **结束方式**: closed / transferred
- **结束时间**: YYYY-MM-DD HH:mm
- **Task Owner 处理**【必填，按结束方式区分】:
  - **正常 Close**：未完成 Task 释放 Owner（置空 + Task 变更记录登记），Task 保持 IN_PROGRESS/BLOCKED，不回退状态（standards/task-management.md 规则 T-15）；已完成 Task 按其状态（DONE 等）记录。
  - **Transfer**：按 handoff.md 阶段 B（规则 H-12 原子持久化），将 Owner 更新为接管方约定标识或 `pending-transfer`（**不得按普通 Close 置空**），由接管 Session 通过 Resume 改写为新 Session ID；原 Session 的 TRANSFERRED 与 Transfer COMPLETED 作为**同一最终 product-docs Commit** 提交，**远端确认包含该 Commit 后才远端生效**（Push 失败则远端权威仍 ACTIVE，不伪装 COMPLETED）。
  - **Resume（接管方填写）**：新 Session 完成接管校验后，将 Owner 更新为本新 Session ID。
  - **transfer-cancel-reclaim（接管方填写）**：原已TRANSFERRED、可绑定的已Push B被作废时，Owner 由空改写为本新 Session ID；注明被作废 Transfer ID 与原 Session ID；**旧 Session 保持 TRANSFERRED，不得复活**（standards/task-management.md 规则 T-16、session-lifecycle.md 规则 S-09）。
- **关联**: handoff.md 中的 Transfer ID（如 transferred）
- **结束时 Git 现场**: 各仓库 Branch / Commit / 工作区状态（如实记录，不擅自清理）

### 5.1 Close持久化观察【Close必填；不是Session状态】

> 权威：session-lifecycle.md §5.3.1～3。记录本次观测时间；默认Close只本地，其余NOT RUN。当前事实必须由Git重算，不依赖旧PASS/NOT RUN。Commit自身SHA不预填进自身记录，不使用SELF；后续审计另行授权。失败后只persist-only，不复活CLOSED。

| 观测时间 | 本地Close | 文档Commit（完整SHA / NOT RUN / FAIL） | Remote / Branch / 包含验证 | 独立副本回读 | 证据 |
|---|---|---|---|---|---|
| YYYY-MM-DD HH:mm | PASS / FAIL / BLOCKED | NOT RUN | NOT RUN（无法验证=UNKNOWN） | NOT RUN | 三记录与Git现场 |

- Close持久化授权：decisions.md条目（确认人/时间/Feature/Task/Session、remote/branch、操作、精确文件及审核版本）。
- 未提交代码与原现场限制：路径/差异/处理建议；未Push或未提交内容不能因关闭变成跨机可恢复。
- 下一入口：persist-only补持久化；或满足最新远端Close/Owner空和完整现场后normal-reclaim。

## 6. 状态变更记录【必填】

| 日期 | 状态 | 操作者 | 说明 |
|---|---|---|---|
| YYYY-MM-DD HH:mm | ACTIVE | 本 Session | 启动并认领 TASK-001 |

## 7. 认领确认观察（T-17）

> 本地ACTIVE/Owner只是候选；全部专属前置、具体授权、普通Push和独立fresh确认之后才有执行权限。确认不是新状态。认领C不使用SELF；承载C自身的记录写NOT RUN，真实SHA通过Git唯一message/外部凭证定位，不循环提交。

| 观测时间 | 来源路径/原Session/Transfer | 权威remote/branch | 父tip | 实际认领C | 当前tip/Owner/执行环境核对 | 专属前置 | 证据 |
|---|---|---|---|---|---|---|---|
| YYYY-MM-DD HH:mm | new / normal-reclaim / resume / transfer-cancel-reclaim | 明确配置 | 实际完整SHA | NOT RUN（提交后从Git定位） | NOT RUN（不能由旧PASS推断） | NOT RUN | 只读校验/授权记录 |

未经确认候选不允许开工；失败保留修改，按T-17复验同一真实C，不复制身份/复活旧Session/重放旧认领。
