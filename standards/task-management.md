# Task Management — 任务管理规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §5
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义 Feature / Task / Subtask 的层级、状态机、Owner、依赖和认领规则，保证多个 Session 可以安全分工与接力。

**适用范围**：product-docs 仓库中 `features/` 下所有 Feature 目录。

**边界**：Session 是执行载体，不属于任务层级；Session 的状态见 `session-lifecycle.md`，两套状态不得混用。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Feature | 完整业务需求或工程改造，目录 `features/[<group>/...]FEATURE-NNN-<slug>/`（记为 `<feature-dir>`，`<slug>` 必填，`FEATURE-NNN` 全产品唯一） |
| Task | 可独立交付的工作包，文件 `<feature-dir>/tasks/TASK-NNN.md` |
| Subtask | 分配给 Session 执行的具体工作单元，记录在所属 Task 文件的 Subtask 列表中，ID `TASK-NNN-S1` |
| Owner | 当前认领该 Task 的 Session ID；是临时归属，不是永久归属 |
| Repository | Task 涉及的代码仓库名，必须与 `workspace.yaml` 中的仓库名一致 |

**规则 T-01**：一个 Task 必须记录至少一个 Repository；跨仓库工作应拆分为每仓库一个 Task，或用 Subtask 区分仓库。

**规则 T-02**：一个 Task 可由多个 Session 先后执行；一个 Session 可执行多个 Subtask；v0.1 建议一个 Session 聚焦一个主要 Task。

**规则 T-03**：每个 Task 独立文件，避免并发覆盖；Subtask 不单独建文件。

---

## 3. Task 状态机

状态集合（唯一权威定义，其他文档引用本表）：

| 状态 | 含义 |
|---|---|
| TODO | 尚未准备（依赖未满足或未拆分完成） |
| READY | 依赖满足，可以执行 |
| IN_PROGRESS | 执行中 |
| BLOCKED | 受阻（必须注明阻塞原因与来源） |
| REVIEW | 等待审查 |
| DONE | 完成（通过验收，见规则 T-14） |
| CANCELLED | 取消（必须记录取消原因与决策人） |

合法状态转换：

| 从 | 到 | 触发条件 |
|---|---|---|
| TODO | READY | 依赖 Task 全部 DONE 且用户/规划者确认可执行 |
| READY | IN_PROGRESS | Session 认领（Owner 变更 + 时间戳） |
| IN_PROGRESS | BLOCKED | 遇到阻塞（记录原因） |
| IN_PROGRESS | REVIEW | 实现 + 自测完成，提交审查 |
| IN_PROGRESS | TODO | 用户明确退回（罕见，需记录） |
| BLOCKED | IN_PROGRESS | 阻塞解除（记录解除说明） |
| REVIEW | DONE | Review 通过且满足规则 T-14 全部条件（必要验收测试 PASS 等） |
| REVIEW | IN_PROGRESS | Review 不通过（记录整改项） |
| TODO / READY / IN_PROGRESS / BLOCKED | CANCELLED | 用户决策取消 |

**非法转换处理规则**：

- **规则 T-04**：DONE 不能被普通执行流程改回 IN_PROGRESS。确需返工时，创建新 Task（或 Subtask）并在新任务中引用原 Task，原因记录到 `issues.md`；由用户明确批准的返工可在原 Task 记录返工备注，但必须留决策痕迹。
- **规则 T-05**：CANCELLED 不能被继续执行。任何 Session 遇到 CANCELLED Task 必须停止，如需重启按新 Task 处理。
- **规则 T-06**：TODO 不能直接进入 IN_PROGRESS（必须先 READY）；REVIEW 不能直接进入 READY/BLOCKED；BLOCKED 不能直接进入 REVIEW/DONE。
- **规则 T-07**：每次状态变更必须更新 Task 文件中的 `Status` 字段、`Last Updated` 时间和变更记录行，状态变更必须可追溯到具体 Session 或用户。

---

## 4. Owner 与认领规则

**规则 T-08**：认领记录 = 将 Task 的 `Owner` 字段写为本 Session ID（首次认领时状态置为 IN_PROGRESS），并在 Task 文件变更记录中登记。释放 = 将 `Owner` 置空并在变更记录登记释放原因与时间；**释放不改 Task 状态**（见规则 T-15）。移交给下一个 Session 的另一种方式是 Transfer 移交，须按 `handoff.md` 执行。认领记录只有通过T-17远端确认后才授予执行权限；本地候选不允许开工。

> `pending-transfer` 是 Transfer 期间的**去向占位**，不是执行者，也不构成可继续写入的授权。Transfer 作废时必须把它**释放为空**（`handoff.md` H-14），不得把 `pending-transfer` 当成真实 Owner 继续执行。

**规则 T-09**：认领前必须检查：(1) Task 状态为 READY，**或为 IN_PROGRESS / BLOCKED 且 Owner 已释放**（按规则 T-15 的原 Session 状态表判定是否允许接管）；(2) 无其他 ACTIVE Session 的 Owner；(3) 依赖 Task 已 DONE（或 Task 为 IN_PROGRESS 重新接管时，依赖满足情况已在 Handoff 记录）。任一不满足则不得认领。

**规则 T-10**：Task 的 Owner 变更只能通过：Session 正常释放后重新认领（规则 T-15）、Transfer 移交（见 `handoff.md`）、用户指派。不实现锁服务；按已批准的T-17以普通Push竞争及独立回读确认权限。失败者停止；只有完整确认的当前Owner可以继续（见 `collaboration.md` C-08）。

**规则 T-11**：Subtask 状态沿用 Task 状态集合，记录在 Task 文件内；Subtask 新增必须记录来源、原因和影响（Baseline §5），影响需求范围/架构/验收标准时需用户确认（见 `exception.md`）。

**规则 T-15（正常释放与重新接管，不新增 Task 状态）**：

1. Session 正常 Close 时（`session-lifecycle.md` 规则 S-07），未完成的 Task：**Owner 置空并登记释放记录，Task 保持 IN_PROGRESS（受阻则 BLOCKED）**，不回退到 READY，不变更为其他状态。
2. 新 Session 是否允许接管 IN_PROGRESS、Owner 为空的 Task，按**原 Session 状态**决定：

   | 原 Session 状态 | 接管路径 | 说明 |
   |---|---|---|
   | CLOSED | 允许 normal-reclaim | 必须通过全部常规认领检查（本规则 3） |
   | TRANSFERRED + 最近 Transfer 未作废 | **只能 Resume，不允许 normal-reclaim** | 走 `handoff.md` §5 全量校验（跨电脑接力必须用两阶段协议，不得绕过） |
   | TRANSFERRED + 最近 Transfer 记录已标注 `- 作废: CANCELLED` | **只能 `transfer-cancel-reclaim`（规则 T-16）** | Transfer 产物已被用户作废，Resume 不再成立、normal-reclaim 也不成立；**不得混用** |
   | ACTIVE / PAUSED | **禁止接管** | 原 Session 仍可能写入，存在双写风险 |
   | 不存在 / 状态无法确认 | **停止，请求用户确认** | 不得猜测原 Session 状态后接管 |

3. normal-reclaim 仅适用于**新 Session 已经能够读取最新的 Task、Session、Handoff 和 Git 现场**的情况；接管前置校验：
   - **Close持久化门槛**（session-lifecycle.md §5.3.3）：创建新Session/改Owner前显式fetch指定product-docs remote/branch，从同一最新tip核对原CLOSED及Owner空；本地CLOSED但远端ACTIVE/旧Owner、未知远端、记录不一致均STOP。已关闭只是本地事实时先按S-07 persist-only补做，不重Close/复活旧Session。
   - Task 状态为 IN_PROGRESS / BLOCKED 且 Owner 为空；
   - 原 Session 状态为 CLOSED（按上表）；
   - 读取最近 Handoff，确认其 Git Snapshot 与各仓库实际现场一致（分支一致；工作区差异如实核对）；
   - 依赖满足情况与未完成事项以 Handoff + Task 文件为准。
4. 校验通过后按规则 T-08 认领（Owner 写入新 Session ID），在 Task 变更记录登记接管来源（normal-reclaim，注明原 Session ID）。
5. **防止双接管**：全部T-15.3专属前置通过后，按T-17准备仅含获准文档的候选认领、普通Push并独立回读。远端确认前不开工；不以“尽快Push”弥补本地认领窗口，失败/未知不得重放旧候选。
6. **跨电脑接力不得绕过 Transfer/Resume**：原 Session 是 TRANSFERRED 且最近 Transfer 未作废时，或现场仍在另一台电脑时，必须使用 `handoff.md` 的两阶段协议与 Resume 校验，不得用 normal-reclaim 替代。**最近 Transfer 已作废且原 Session TRANSFERRED时按 T-16/H-14 的专用路径；原会话本人合法 Close 后 CLOSED可按本条完整现场要求 normal-reclaim，再重走新 Transfer。无 B 的 PREPARING放弃不自动释放/转移 Owner。不能以作废绕过现场或跨电脑限制。**

**规则 T-16（Transfer 作废后的恢复性认领 `transfer-cancel-reclaim`，不新增状态）**：

适用场景：独立身份/版本证据确认一个已 Push 的 B，Post 校验（Q2~Q8）失败，用户按 D-12 路径 A 将其**作废**（Q4可令其Status错误为PREPARING，保留错误历史值，不影响“确有已Push B”的严格证据门槛；无B PREPARING放弃不适用）（`handoff.md` 规则 H-14）。此时原 Session 仍是 TRANSFERRED、Task Owner 已被释放。

1. **为什么不能用现有两条路径**：
   - normal-reclaim 要求原 Session 为 CLOSED（T-15.2），此处是 TRANSFERRED；
   - Resume 要求最近 Transfer 有效且未作废（`handoff.md` §5 校验 1），此处已作废。
   两条路径都不成立，若强行套用就是绕过规则。
2. **前置条件**（全部满足，缺一即停止）：
   - 最近 Transfer 记录含 `- 作废: CANCELLED`，且登记的 B Commit SHA 为完整 40 位，并可独立绑定Task/原Session/Transfer且目标远端包含；
   - 原 Session = TRANSFERRED（ACTIVE / PAUSED 一律停止）；
   - Task 状态 ∈ {IN_PROGRESS, BLOCKED} 且 **Owner 为空**（作废时已按 T-08 释放）；
   - `decisions.md` 有本 Task 的恢复授权（授权人、时间、Task ID、被作废 Transfer ID、新 Session ID、恢复范围）。
3. **认领动作**：按 T-08 将 Owner 写为新 Session ID；变更记录注明来源 `transfer-cancel-reclaim`、被作废 Transfer ID 与原 Session ID。**Task 状态不变**（不回退 READY，不新增状态）。本动作只是候选登记，执行权限还须满足T-17；不改变T-16/H-14的作废和旧Session前置。
4. **之后的工作必须走新的 Transfer ID**（`handoff.md` H-14 第 3~4 条）：新 Transfer 记录用 `- Supersedes: TRANSFER-NNN（CANCELLED）` 引用旧记录，旧记录与旧 B Commit 原样保留。
5. **禁止**：不得把 normal-reclaim 用于 TRANSFERRED；不得把 `transfer-cancel-reclaim` 描述成 Resume；不得复活原 Session；不得删除或改写旧 Transfer 记录与旧 B Commit。

---

### T-17 认领确认与执行权限（决策B；唯一权威）

适用于READY新认领、normal-reclaim、Resume及transfer-cancel-reclaim。**认领记录≠有效执行权限**；不新增状态。各路径先满足原有T-09/T-15/T-16、S-08/S-09、H-13/Post/Resume等全部专属前置，不能用本规则替代它们。

1. **唯一权威/授权**：开发者明确product-docs remote/branch、执行环境和认领文档集合及Commit/Push授权；所有竞争者使用同一分支、独立工作副本。未获具体持久化授权只做只读preflight，不开工。测试授权不扩大为业务仓库操作权限。
2. **先完整preflight**：显式fresh fetch，读取同一tip的Feature/Task/Session/Transfer/Decision；当前docs branch/HEAD等于tip且工作区/Index干净，代码branch/SHA/现场符合对应路径，依赖满足，Owner可接管。产品内所有Feature的Session索引/基本信息查重，拟用ID唯一、执行环境标识区分执行者（同一工具/电脑上的不同会话也须带不同的会话实例标识；不能复用模板中的相同工具+电脑示例串）。未知/缺字段/重复身份/异常历史STOP；失败不创建Session、不改Owner或其他接管记录，也不清理用户修改。
3. **候选C**：全部前置后，在获准隔离副本从该tip准备仅含本Task、新Session及明确获准handoff/decisions/progress文档的提交；不得改其他Session。唯一subject为`docs(FEATURE-NNN): claim TASK-NNN SESSION-YYYYMMDD-NNN`；C须唯一真实完整SHA、仅一个父提交且等于观察tip，实际文件集合精确匹配授权。首次READY→IN_PROGRESS，其余状态按原路径保持。候选可用ACTIVE/Owner格式，但**仅本地候选无执行权限**；记录确认NOT RUN，不预填C自身SHA，不用Transfer SELF。
4. **普通Push竞争**：推明确C到唯一权威branch，不推无关后续HEAD，不force/merge/rebase/cherry-pick旧候选。两个从同tip生成不同C的遵规执行者至多一方被接受。失败者保留候选、不开工；重新只读观察后已有Owner即STOP，不自动把旧认领重放到新tip。另一个Task导致拒绝也须重新完整preflight和新候选，不复用旧证据。
5. **独立确认**：不依赖Push退出码。fresh fetch与ls-remote观察同一tip，验证真实C/父tip/subject/完整文件与身份；C为该tip祖先；**最新**Task Owner=本Session、Session ACTIVE、Feature/Current Task/执行环境一致且无另一非终态执行者冲突，专属前置仍成立。历史contained但新Owner/终态/未知必须STOP。所有条件PASS后才允许代码执行。普通Decision不得绕过身份、版本、Q7/Q8或其余检查。
6. **未知/重试/重返**：Push拒绝、响应中断或远端未知均先无权限，独立观察同一真实C；已生效只补确认，不创建第二C/Session、不改Owner。远端无法独立确认就STOP，不猜成功/失败。原执行者中断后须确认其已停止；同一执行环境可复验原C，其他执行者不能复制同ID/机器标识冒用，仍须原合法恢复/Transfer路径。重返工作先fresh复验最新Owner；离线ACTIVE无权跨机开工。
7. **证据与边界**：输出C/父tip/观察tip/remote/branch/文件集合、身份、专属前置结果及确认状态；可另行授权归档观察凭证，不循环提交C自身SHA。`scripts/claim-check.py`只提供Git/正式模板身份的机械证据，始终不授予写权限、不执行状态转换；Skill必须独立完成完整生命周期/授权校验。PASS不等于所有业务规则通过。不承诺抵抗恶意force push、冒用身份或任意历史改写，不提供跨仓库事务。

批准依据：`docs/batch4/batch4c-decision-b.md`；冻结Design Baseline不改写。


## 5. 依赖规则

**规则 T-12**：依赖用 Task ID 列表表达（`Depends On` 字段），只允许依赖同一 Feature 内的 Task；跨 Feature 依赖记录为 Issue 并由用户处理。

**规则 T-13**：依赖必须无环；Planning 阶段须检查，发现环视为规划缺陷，回到 Planning。

**规则 T-14（DONE 判定与四个状态的区分）**：

DONE 判定条件（三项缺一不可）：

1. **实现与自测完成**，测试状态按 §5.1 如实记录。
2. **必要验收测试通过**：所有适用且必要的验收测试（对应 requirement.md 的 AC）必须 PASS；NOT RUN、BLOCKED、FAIL 一律不得视为通过。确需豁免某项测试时，必须由用户明确批准并记录到 `decisions.md`（含豁免项、原因、批准人）。**Review 结论不能替代测试证据。**
3. **Review 通过**：M / L 复杂度执行正式 Review 并保留记录（`templates/review.md`）；S 复杂度允许轻量自检，不强制创建独立 Review 文件，自检结果（检查项与结论）记录于 Task 文件（差异定义见 `workflow.md` §4）。

AI 不得将未执行测试的任务标记为 DONE。

**Git Push 不是 DONE 的硬性前置条件**。Push 状态独立如实记录（Task 文件与 Handoff 的 Git Snapshot），适用以下规则：

- Push 失败不等于开发未完成；DONE 的 Task 可以存在未推送提交，但必须如实记录，且在进入 Delivery 前处理完毕（成功推送，或用户明确决策的处理方式）。
- Session Transfer 阶段 A 要求所有相关仓库 Push 成功（`handoff.md`），与 DONE 判定相互独立。
- Feature 最终交付（`workflow.md` 阶段 6）前，所有 DONE Task 的提交必须已推送并记录最终 Commit SHA。

四个相关状态的区分（不得混淆）：

| 状态 | 位置 | 含义 |
|---|---|---|
| 开发完成 | Task 进入 REVIEW | 实现 + 自测完成，提交审查（IN_PROGRESS → REVIEW） |
| Review 验收 | Task 状态 REVIEW → DONE | 审查结论 PASS（整改则回 IN_PROGRESS） |
| Git Push 状态 | Task 文件 / Handoff Git Snapshot | 各仓库是否已推送，独立如实记录 |
| 交付状态 | delivery.md | Feature 级最终验收（DELIVERED / PARTIALLY_DELIVERED / REJECTED） |

依据：Design Baseline v0.1 §8「WIP 规则」——完成任务后正常进行 Review 和 Delivery；Baseline 未将 Push 列为 Task 完成条件，Push 属于 Transfer（§9）与交付环节要求。本修订不改变基线，仅澄清原 T-14 将 Push 混入 DONE 条件的歧义。

### 5.1 测试状态集合（唯一定义）

| 状态 | 含义 |
|---|---|
| PASS | 实际执行且通过 |
| FAIL | 实际执行但失败 |
| NOT RUN | 未执行 |
| BLOCKED | 因环境、依赖或外部条件无法执行 |

Task、Review、Delivery、Handoff 中的测试记录一律使用本集合；报告用语与 IMPLEMENTATION-AND-ACCEPTANCE §7.3 一致。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| 认领冲突（两个 Session 同时 Owner） | 双方停止写入，报告用户裁决 |
| 依赖 Task 长期 BLOCKED | 升级 Blocker（见 `exception.md`），评估是否取消或重排下游 Task |
| 开发中发现必须扩大范围 | 记录 Issue，请求用户确认；不得擅自扩大（见 `exception.md` 人工决策边界） |
| Task 文件与实际状态不符 | 以 Git 提交历史与 Handoff 为准修正，修正记录写入变更记录 |

---

## 7. 与其他规范的关系

- Task 的执行载体与 Owner 的生命周期 → `session-lifecycle.md`
- Owner 跨电脑移交 → `handoff.md`（Transfer 两阶段协议）
- 状态 REVIEW 对应的 Git 审查 → `git-workflow.md`、Skills `code-review`
- Feature 目录结构 → `workflow.md` §2 与 Baseline §11

---

## 8. 示例

`features/auth/FEATURE-001-login/tasks/TASK-001.md` 摘要：

```markdown
# TASK-001 实现登录 API

- **Status**: IN_PROGRESS
- **Owner**: SESSION-20261118-001
- **Repository**: backend-user
- **Depends On**: （无）

## Subtasks
| ID | 描述 | 状态 | 执行 Session |
|---|---|---|---|
| TASK-001-S1 | 数据库用户表查询 | DONE | SESSION-20261118-001 |
| TASK-001-S2 | Token 签发与校验 | IN_PROGRESS | SESSION-20261118-001 |

## Status History
| 日期 | 状态 | 操作者 | 说明 |
|---|---|---|---|
| 2026-11-18 10:02 | READY | 用户 | 依赖确认 |
| 2026-11-18 10:15 | IN_PROGRESS | SESSION-20261118-001 | 认领 |
```
