# Glossary — 术语与 ID 索引

- **版本**：v0.1
- **性质**：术语**索引**，指向各规范中的唯一定义；本文件不定义第二套规范，不与 standards/ 重复维护同一事实。
- 一致性原则：所有状态、ID 格式、字段名以本表指向的来源为准；修改时先改来源规范，再同步本索引。

## 1. ID 格式（全项目统一）

| 实体 | 格式 | 示例 | 记录位置 |
|---|---|---|---|
| Feature | `FEATURE-NNN` | FEATURE-001 | 目录 `features/[<group>/...]FEATURE-NNN-<slug>/`（全产品 `FEATURE-NNN` 唯一，`<slug>` 必填，`<group>` 为 0 层或多层需求主题/阶段分组，如 `billing/s3`） |
| Task | `TASK-NNN` | TASK-001 | tasks/ 文件 |
| Subtask | `TASK-NNN-Sn` | TASK-001-S1 | Task 文件内 |
| Session | `SESSION-YYYYMMDD-NNN` | SESSION-20261118-001 | sessions/ 文件（创建前查重，规则 S-01） |
| Transfer | `TRANSFER-NNN` | TRANSFER-001 | handoff.md 内嵌记录 |
| Issue | `ISSUE-NNN` | ISSUE-003 | issues.md |
| Hotfix Task | `HOTFIX-NNN` | HOTFIX-001 | tasks/HOTFIX-NNN.md（与 TASK-NNN 前缀不同、编号各自独立递增、共用 Task 状态机与模板；引用一律完整 ID，见 exception.md 规则 E-06） |
| Review | `REVIEW-TASK-NNN-m`（m 为轮次，从 1 递增） | REVIEW-TASK-001-1 | reviews/REVIEW-TASK-NNN-m.md（文件名含完整 Review ID，每轮独立保存，历史不覆盖；M/L 正式 Review 适用，S 级用 Task 内自检） |
| 验收标准 | `AC-N` | AC-1 | requirement.md |

日期格式：`YYYY-MM-DD`，时间戳：`YYYY-MM-DD HH:mm`（本地时区）。

## 2. 状态集合（唯一定义来源）

| 状态集 | 取值 | 唯一定义来源 |
|---|---|---|
| Task 状态 | TODO / READY / IN_PROGRESS / BLOCKED / REVIEW / DONE / CANCELLED | standards/task-management.md §3 |
| Session 状态 | ACTIVE / PAUSED / BLOCKED / TRANSFERRED / CLOSED | standards/session-lifecycle.md §3 |
| Transfer 状态 | PREPARING / COMPLETED | standards/handoff.md §2 |
| 测试/验收结果 | PASS / FAIL / NOT RUN / BLOCKED | standards/task-management.md §5.1（与 IMPLEMENTATION-AND-ACCEPTANCE §7.3 一致） |
| 复杂度 | S / M / L | standards/workflow.md §4 |
| 交付状态 | DELIVERED / PARTIALLY_DELIVERED / REJECTED | templates/delivery.md §1 |

> 注意：Task 状态与 Session 状态中同名 BLOCKED 属两套状态机，分别描述任务受阻与会话受阻，按上下文区分，不得互相改写。Transfer 状态描述交接协议进度，与 Session 状态 TRANSFERRED 不同：Transfer COMPLETED 且 product-docs 最终 Push 成功，是原 Session 置 TRANSFERRED 的前置条件（standards/handoff.md 规则 H-03 / 阶段 B 第 6 步）。

## 3. 关键字段命名（模板 ↔ 规范对应）

| 字段 | 出现模板 | 规范依据 |
|---|---|---|
| Repository（Task 所属仓库） | task.md | task-management.md 规则 T-01 |
| Owner（Task 当前认领 Session ID） | task.md | task-management.md §4 |
| Status / Last Updated / 状态变更记录 | task.md、session.md | T-07、S-05 |
| Git Snapshot（Branch / Commit / Push Status） | handoff.md；task.md §4.1（Push 状态） | handoff.md §3、规则 H-13（Commit 列取值：代码仓库行完整 40 位 SHA、product-docs 行 `SELF`）、task-management.md 规则 T-14 |
| `SELF` / `PENDING`（Git Snapshot product-docs 行的 Commit 取值） | handoff.md §1.2 | handoff.md 规则 H-13（`SELF` 仅用于 Transfer 完成态，定位流程 S1~S10；`PENDING` 用于其他所有快照，不是交接凭据） |
| Working Tree | handoff.md | handoff.md §3 |
| Current Task / Owner（执行环境） | session.md | session-lifecycle.md §2 |
| Depends On | task.md | task-management.md §5 |
| AC-N 验收标准 | requirement.md、review.md、delivery.md | workflow.md §3 |

## 4. 关键流程术语

| 术语 | 定义来源 |
|---|---|
| Workspace / product-docs / workspace.yaml | standards/workspace-management.md §2 |
| WIP Commit | standards/git-workflow.md §2 |
| Checkpoint / Close / Resume | standards/session-lifecycle.md §5 |
| normal-reclaim（正常释放后接管） | 仅适用于原 Session CLOSED：Session 正常 Close 释放 Owner（Task 保持 IN_PROGRESS），新 Session 已能读取最新 Task/Session/Handoff/Git 现场，走常规认领，不走 Transfer 协议：task-management.md 规则 T-15、session-lifecycle.md 规则 S-08 |
| Resume（Transfer 后接管） | 仅适用于原 Session TRANSFERRED，须通过 handoff.md §5 全量校验；TRANSFERRED 不得走 normal-reclaim；跨电脑接力必须用两阶段协议 |
| Feature Coordinator | standards/collaboration.md §2 |
| Handoff（现场快照 + Transfer 记录） | standards/handoff.md §3 |
| SELF（Transfer 完成态的自引用标记） | standards/handoff.md 规则 H-13：Git Snapshot 中 product-docs 行的 Commit 列，**仅在 Transfer 完成态下有效**，严格指「承载本次 Transfer COMPLETED 记录的那一次 product-docs Commit」。不是 HEAD、不是最近一次提交、不是最后修改 handoff.md 的提交，**也不指普通 Checkpoint / Close 快照**；定位必须走 S1~S10 |
| PENDING（非 Transfer 快照的占位标记） | standards/handoff.md 规则 H-13：Git Snapshot 中 product-docs 行的 Commit 列，用于 A1 PREPARING / Checkpoint / Close 等**所有非 Transfer 完成态快照**，表示写入时承载它的 Commit 尚未创建。**不是交接凭据**，Resume 遇到即拒绝 |
| Hotfix / Issue / Decision / Blocker | standards/exception.md §2 |

## 5. 其他统一约定

- **Skills 形态**：工具无关的 `SKILL.md`（Markdown 指令）；Claude Code、Codex 等只提供适配说明，不维护第二套核心流程，不依赖特定工具的 Session 机制（已确认约束，见实施任务）。
- **workspace.yaml 解析**：统一使用 yq（v4），脚本启动时检查依赖与版本，缺失即报错退出；不自建降级解析器（standards/workspace-management.md 规则 WS-02）。
- **事实来源**：代码状态以 Git 为准；研发过程以 product-docs 为准；两者由 Handoff 连接（Baseline §9）。
