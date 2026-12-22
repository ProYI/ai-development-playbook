# 模板：handoff.md（工作现场快照与交接记录）

<!--
使用说明：
1. 复制到 features/[<group>/...]FEATURE-NNN-<slug>/handoff.md，全 Feature 唯一一份，追加维护。
2. 结构分两部分：当前现场快照（刷新）+ Transfer 记录（追加，按 TRANSFER-NNN 保留历史）。
3. Transfer 记录内嵌于本文件，不单独建 Transfer 文件（已确认约束）。
4. Transfer 状态（PREPARING / COMPLETED）描述交接协议进度；
   Session 状态（ACTIVE / TRANSFERRED 等）见 session 模板——两套状态不得混用。
5. PREPARING 中断后必须恢复原 Transfer 记录（追加恢复说明），不得覆盖原记录、
   不得伪造完成状态（standards/handoff.md 规则 H-04）。
-->

# FEATURE-NNN Handoff

## 1. 当前现场快照【必填】

- **最后更新**: YYYY-MM-DD HH:mm
- **更新者**: Session ID / 用户

### 1.1 进度摘要【必填】

- 当前 Task 与状态、进行中的 Subtask、本次推进到哪里。

### 1.2 Git Snapshot【必填】

> Commit 列取值规则（standards/handoff.md 规则 H-13）：
> - **代码仓库行**：完整 40 位 SHA（= A2 记录并经远端验证的目标 Commit）。短 SHA / 分支名 / `HEAD` / `SELF` / `PENDING` / 占位符一律不合格。
> - **product-docs 行**，按快照状态二选一，**不得混用**：
>   - **Transfer 完成态**（最近一条 Transfer 为 COMPLETED，且本快照与该记录的 B Commit 同属一次提交）→ 写 `SELF`。
>   - **其他所有情况**（A1 PREPARING、Session Checkpoint、Session Close）→ 写 `PENDING`。
> - 任一行为空 → Handoff 不完整，Resume 拒绝执行（standards/handoff.md §5 校验 5）。`PENDING` 同样不是交接凭据。
> - **Branch 列**：代码仓库行必须等于该仓库 **A1 记录的 Branch**（P4 的权威来源，A2 记录不单列 Branch）；product-docs 行必须等于本次 B Commit 推送的目标分支（P7）。**两类 Branch 属不同校验，不得交叉比较**——product-docs 目标分支与某个代码仓库 A1 Branch 不同是正常情况，不构成不一致。任一不符 → Pre-Commit 拦截。

| Repository | Branch | Commit | Push Status |
|---|---|---|---|
| product-docs | feature/FEATURE-001-login | SELF / PENDING（见上） | pushed |
| backend-user | feature/FEATURE-001-login | （完整 40 位 SHA） | pushed |

> **Close补充**：product-docs仍PENDING，不是Transfer凭据。关闭Commit SHA在Session持久化观测/独立审计报告中记载，不能为记录自身SHA改SELF或循环提交。Start按S-08读取最新远端CLOSED/Owner释放与完整现场；本地Close不等于远端可接管。

### 1.3 Working Tree【必填】

- 各仓库工作区是否干净；不干净时逐仓库列出未提交文件与处理建议（如实记录，不擅自清理）。

### 1.4 测试状态【必填】

> 集合见 standards/task-management.md §5.1：PASS / FAIL / NOT RUN / BLOCKED，如实填写。

| 测试项 | 状态 | 说明 |
|---|---|---|

### 1.5 问题与风险【必填】

- 新发现的 Issue / Hotfix / Subtask / 设计变化：来源、原因、影响（standards/exception.md 规则 E-03）；引用 issues.md / decisions.md 条目，不复制维护。

### 1.6 下一步计划【必填】

- 建议的接续步骤。

## 2. Transfer 记录【按需追加】

> 协议与持久化顺序（规则 H-09/H-10）：A1 先在 product-docs 建立 PREPARING 记录（含各仓库
> Base SHA 基线）并 Push 远端 → A2 逐代码仓库 WIP Commit + Push + 远端 SHA 验证 + 更新目标
> Commit SHA，**每完成一个仓库即尝试持久化 product-docs 进度** → B 全部代码仓库成功且进度
> 已持久化后更新 Owner/Session/Handoff/Snapshot 并最终 Push product-docs；**只有最终
> product-docs Push 成功后原 Session 才置 TRANSFERRED**。A2 进度 Push 失败时未持久化但
> 代码侧已成功的事实不回滚，恢复时按 H-10 用 Base SHA + 远端 SHA + WIP Commit 核实，
> 明确成功才跳过、无法确认即停止报告用户（不猜测、不重复覆盖）。
>
> B 阶段提交前后必须分别执行规则 H-13 的 **Pre-Commit（P1~P12，校验暂存区与预期 message）**
> 与 **Post-Commit（Q1~Q8，校验真实 Commit 与可定位性）**；B Commit 的 message 为强制格式，
> 不得改写（SELF 定位依赖它）。

### Transfer: TRANSFER-001

- **From**: SESSION-20261118-001
- **To**: 接管前为 pending；接管后回填新 Session ID
- **Status**: PREPARING / COMPLETED（**只有这两个状态**；作废见下「作废标注」，不是第三个状态）
- **Supersedes**【仅作废后重做的新 Transfer 填写】: TRANSFER-NNN（CANCELLED，B Commit=…）——旧记录与旧 B Commit 原样保留
- **作废标注**【仅用户批准后追加；H-04/H-14】：按有无已Push B与原Session真实状态填写，下方R2结构说明；不改历史Status。已Push B登记实际完整SHA；无B PREPARING只登记未创建事实、不填假SHA/SELF。TRANSFERRED合法释放后T-16；ACTIVE仅本人正常Close后T-15；无B放弃保持合法ACTIVE/Owner。
- **创建时间**: YYYY-MM-DD HH:mm
- **阶段 A1 记录**【必填】:
  - PREPARING 记录已写入 product-docs 并 Push 远端：success / failed（时间戳）
  - 各仓库基线表：

    | Repository | Branch | Base Commit SHA（真实远端，规则 H-11） | 获取方式（refspec fetch / ls-remote） | 初始工作区 | 初始 Push 状态 |
    |---|---|---|---|---|---|
    | backend-user | feature/FEATURE-001-login | （操作前远端基线 SHA） | refspec fetch / ls-remote | clean / dirty | pending |

  - **领先提交登记（仅 A1 情况 B 且用户已明确授权时填写；未授权或无领先提交时省略）**：

    > 本表提交是本次 Transfer 的**既有提交**（A1 之前已存在于本地），**不是 A2 新生成的 WIP Commit**。
    > 未取得用户对具体提交的明确授权，不得 Push、不得纳入本次 Transfer（standards/handoff.md A1 情况 B）。

    | Repository | Ahead Commit SHA | Commit Message | 简要内容（diff 摘要） | 授权依据 |
    |---|---|---|---|---|
    | backend-user | abc1234 | feat(TASK-001): ... | （一句话摘要） | 用户于 YYYY-MM-DD HH:mm 明确授权纳入本次 Transfer |

  - 领先提交全部可证明属于当前 Session 的当前 Task 仍须逐项列出并取得用户明确授权；用户对 Transfer 的一般请求不构成自动 Push 授权。

- **阶段 A2 记录**【必填】:

  > Branch 不在此重复登记：A2 的 WIP Commit 与 Push 一律继承该仓库 **A1 记录的 Branch**；
  > Pre-Commit P4 校验 Snapshot Branch 与 **A1 Branch** 一致（规则 H-13）。

  | Repository | WIP Commit | Push 结果 | 目标 Commit SHA（远端验证，完整 40 位） | product-docs 进度持久化 |
  |---|---|---|---|---|
  | backend-user | wip abc1234 | success / failed / pending | （完整 40 位） | success / failed / pending |

  - 每仓库完成后即尝试 Push product-docs；失败项按 H-10 在恢复时核实。
- **阶段 B 记录**【COMPLETED 时必填，写入 B Commit 内，规则 H-12 原子持久化 + H-13 Pre 校验】:
  - 最终状态作为同一 product-docs Commit：Task Owner=pending-transfer、Transfer=COMPLETED、原 Session=TRANSFERRED、Git Snapshot（product-docs 行 = `SELF`）
  - **B Commit message（强制格式，逐字符一致）**：`docs(FEATURE-NNN): transfer TRANSFER-NNN completed`
  - **Pre-Commit 校验结果（P1~P12）**：全部通过 / 失败项（写明编号与原因）
  - **最终 Commit SHA**：`SELF`（B Commit 无法写入自身 SHA；实际 40 位 SHA 记在下方「Post-Commit 审计记录」）
  - **Post-Commit 校验结果**：待审计（B Commit 之后独立提交，见下）
  - 完成时间：YYYY-MM-DD HH:mm

- **Post-Commit 审计记录**【B Commit Push 且 Q1~Q8 通过后，由独立 docs Commit 追加；缺失不影响 Transfer 已生效的事实】:
  - **B Commit SHA（完整 40 位）**：______
  - **Q1 捕获时点**：Commit 后立即 `rev-parse HEAD`（记录时间）
  - **Q2 message**：通过 / 失败（实际 `%s`）
  - **Q3 文件集合**：通过 / 失败（列出实际路径，须恰好等于允许集合）
  - **Q4 / Q5 内容**：通过 / 失败（Transfer Status / From / Session / Owner）
  - **Q6 SELF 未被回填**：通过 / 失败
  - **Q7 四态**：contained（已包含）/ not_contained（确认未包含）/ unknown（无法验证）/ history_anomaly（远端历史异常 → STOP 交用户裁决）；附 `ls-remote` 结果、远端引用 SHA、`B_SHA`、`merge-base` 与 ancestor 结果。**Q7 与 Q8 不适用 `decisions.md` 例外授权**
  - **审计缺失处理**：整块缺失可独立 S1~S10/Q7/Q2~Q6 复验；块存在而 B SHA 为空、非法、重复或错误必须停止，不得视作缺审计。
  - **Q8 定位复验**：S1~S10 返回 SHA == B Commit SHA（是 / 否）；否 → 只能作废重做，不得授权
  - **授权来源与 Task 绑定**：本 Feature 的远端 decisions.md；Task 由 Feature/Transfer From/Session Current Task/Task 文件共同核验，凭据含 Task 时必须匹配。已 Push 旧 B 重跑真实 Post/历史检查，不能伪造 Pre PASS 或创建同 ID 第二个 B。
  - **例外授权（仅 Q3 有实际作用域）**：`decisions.md` 逐项条目 `EXC-TRANSFER-NNN-Qn`（授权人 / 时间 / Transfer / Q 编号 / 接受的具体缺陷 / 影响范围）；Q2/Q4/Q5/Q6 失败会破坏可定位性，表现为 Q8 失败，**不得授权**
  - **审计 Commit message**：`docs(FEATURE-NNN): transfer TRANSFER-NNN post-audit`
  - 验证时间：YYYY-MM-DD HH:mm　证据位置：______

- **恢复备注**【PREPARING 中断时必填】:
  - 已完成步骤 / 未完成步骤 / 恢复入口（远端 product-docs Transfer 记录）。
  - 恢复动作只允许追加记录，不得覆盖本 Transfer 原有内容，不得新建 Transfer ID（规则 H-04）。
  - 对每个仓库按 H-10 核实：从 A1 Base SHA 起检查远端分支新增提交，结合 WIP Commit Message（`wip(TASK-NNN): checkpoint before session transfer`）、提交内容与远端实际 SHA 判断；**只有能明确证明目标提交属于本次 Transfer 且远端包含且可由 Base SHA 可达时**才判定成功并跳过；Base SHA 之后有多个无法区分归属的提交、或无法证明归属、或远端分叉、或 Base SHA 不在远端时，**停止并请求用户确认**，不猜测、不重复覆盖、不 force push。
  - A1 情况 B 已登记并授权的领先提交（既有提交，非 A2 WIP Commit）：须满足**提交 SHA 与 PREPARING 记录登记的授权 SHA 完全一致**、远端分支包含、可由 Base SHA 到达，方可判定已成功；**不得仅凭 Commit Message 相似认定**；出现未登记的新提交、无法证明归属的提交、额外分叉或 SHA 不匹配时，停止并请求用户确认（H-10 细则）。

#### 恢复日志（追加式）

| 日期 | 步骤 | 远端核实结果（Base→目标 SHA） | 操作者 |
|---|---|---|---|

### Transfer: TRANSFER-002 …（按需追加，历史记录不删除）

## 3. 使用注意【模板说明，可删除】

- Resume 校验清单见 standards/handoff.md §5：Transfer COMPLETED **且未作废**、Owner 允许、本地干净、远端包含记录的 Commit（product-docs 行 `SELF` 走 S1~S10 定位；`PENDING` 直接拒绝）、分支一致、Handoff 完整、**Post 条件独立复验（Q8 → Q7 → Q2~Q6）**。
- 任一校验失败必须停止接管，不得 reset --hard，不得用 HEAD 或「最近一次提交」替代记录值，不得用审计记录代替复验。
- **Q7 / Q8 不适用例外授权**；`decisions.md` 的例外只对 Q3 有实际作用域。作废后不走Resume；按H-04/H-14分流，仅原TRANSFERRED+已Push B作废走T-16。

## R2 作废/恢复记录填写说明（结构示例，规则仅引用 H-04/H-14）

以下注解追加在对应Transfer记录内部，不改原Status/阶段字段：

```markdown
- 作废: CANCELLED（原因：<真实缺陷>；B Commit：<独立绑定且远端包含的完整40位SHA>；授权：decisions.md <条目>；时间：<时间>）
- 恢复核查：Task=<ID>；原Session=<ID>；观察Owner=<值>；docs tip=<完整SHA>；原写者停止确认=<人/时间/环境/依据>；原现场=<证据>
- 后续来源：原TRANSFERRED→transfer-cancel-reclaim；原ACTIVE→本人合法Close后normal-reclaim（按真实分支填一个）
```

无B PREPARING放弃填写另一种注解，**不出现伪造B SHA字段**：

```markdown
- 作废: CANCELLED（原因：用户放弃；授权：decisions.md <条目>；时间：<时间>）
- B 事实：未创建（原本地与远端已核查；不适用B SHA/SELF）
- 部分操作盘点：<逐仓库Base/目标/branch/实际Push/进度持久化及证据>
- 原Session/Owner：<合法ACTIVE与实际Owner保持，或原本人随后正常Close记录>
```

当前快照product-docs PENDING；保留A1/A2和全部成功/失败Push事实。新Transfer需新ID、Supersedes、重采A1与message无候选检查；上述文字不是Task/Session状态，也不是第三个Transfer状态。
