# Handoff — 交接与现场恢复规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §9
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义 Handoff 文档结构、Session Transfer 两阶段协议和 Resume 校验规则。核心原则：**Git 保存代码现场，Product Docs 保存研发现场，Handoff 连接两者。**

**适用范围**：Feature 目录下的 `handoff.md`；所有 Session 移交（跨 Session、跨电脑）和现场恢复。

**边界**：

- Transfer 记录**内嵌于 Handoff**，不单独创建 Transfer 文件。
- 必须区分两套状态：**Transfer 状态**（PREPARING / COMPLETED，描述交接协议进度）与 **Session 状态**（见 `session-lifecycle.md`，描述会话本身）。两者不得混用或互相替代。
- **对象 ID 前提**：本规范 v0.1 **仅支持 SHA-1 仓库**（对象 ID 为 40 位十六进制）。SHA-256 仓库不在支持范围；`git rev-parse --show-object-format` 非 `sha1` 的仓库不得进入 Transfer。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Handoff | `<feature-dir>/handoff.md`（`<feature-dir>` = `features/[<group>/...]FEATURE-NNN-<slug>`），最新工作现场快照 + 历史 Transfer 记录 |
| Transfer | 一次移交动作，Transfer ID 格式 `TRANSFER-NNN`（Feature 内递增） |
| Transfer 状态 | `PREPARING`（阶段 A 进行中/中断）/ `COMPLETED`（阶段 B 完成），仅描述交接协议。**只有 2 态**：作废是记录级注解 `- 作废: CANCELLED（…）`，**不是**第三个状态（规则 H-14） |
| Git Snapshot | Handoff 中按仓库记录 Branch、Commit、Push 状态的表 |
| Working Tree | 各仓库工作区是否干净的记录 |
| `SELF` | Git Snapshot 中 **product-docs 行专属**的 Commit 列取值，**且仅在 Transfer 完成态下有效**。含义严格限定为：**承载本次 Transfer COMPLETED 记录的那一次 product-docs Commit**。不是 HEAD、不是最近一次提交、不是最后修改 `handoff.md` 的提交、**也不指普通 Checkpoint / Close 快照**（定义与唯一定位流程见规则 H-13） |
| `PENDING` | Git Snapshot 中 **product-docs 行专属**的 Commit 列取值，用于**所有非 Transfer 完成态的快照**（A1 PREPARING 快照、Session Checkpoint、Session Close）。含义：写入该快照时，承载它的 product-docs Commit 尚未创建，因此不可引用具体 SHA，也不可写 `SELF`。`PENDING` **不是**有效交接凭据，Resume 遇到即拒绝（见 §5 校验 5） |

**规则 H-01**：Handoff 是 Git 现场与研发现场的唯一连接点；任何 Session 恢复上下文以最近 Handoff + Task/Issue 记录为准，不依赖聊天记录，不要求读取全部 Git 历史。

**规则 H-02**：Handoff 必须如实记录测试状态；WIP Commit 不代表测试通过，Handoff 不得把未测试内容描述为已验证。

---

## 3. Handoff 结构

`handoff.md` 由两部分组成：

1. **当前现场快照**（每次 Close / Checkpoint / Transfer 后刷新）：进度摘要、Git Snapshot、Working Tree、未提交内容说明、问题与风险、下一步计划。
2. **Transfer 记录**（追加式，按 Transfer ID 保留历史）：每次移交一条记录，含两阶段状态；完成态的 Transfer 记录内含**「Post-Commit 审计记录」子块**（由 B 之后的独立 Commit 追加，不属于 B Commit 内容）。

Git Snapshot 表（每仓库一行；Commit 列取值规则见规则 H-13）。下表为 **Transfer 完成态**示例：

| Repository | Branch | Commit | Push Status |
|---|---|---|---|
| product-docs | feature/FEATURE-001-login | SELF | pushed |
| backend-user | feature/FEATURE-001-login | def5678（完整 40 位 SHA） | pushed |

> 同一张表在 **Checkpoint / Close / A1 PREPARING** 快照中，product-docs 行写 `PENDING`，其余行规则不变。

**Commit 列取值规则（规则 H-13 摘要）**：

- **代码仓库行**：必须写**完整 40 位十六进制 SHA**（即该仓库 A2 记录并经远端验证的目标 Commit SHA）。不接受短 SHA、分支名、`HEAD`、`SELF` / `PENDING` 或任何占位符。
- **product-docs 行**：按快照所处状态二选一，**不得混用**：
  - **Transfer 完成态**（最近一条 Transfer 记录为 COMPLETED，且本快照与该记录的 B Commit 属于同一次提交）→ 写 `SELF`。
  - **其他所有情况**（A1 PREPARING 快照、Session Checkpoint、Session Close）→ 写 `PENDING`。
  - 理由：product-docs 行的真实值由承载它自身的那次 Commit 决定。写具体 SHA 会自相矛盾；写 `SELF` 在非完成态下没有任何可定位对象（S1~S10 依赖 Transfer 记录与强制 message），会造成「有标记但无定义」。

Transfer 记录结构：

```markdown
## Transfer: TRANSFER-001
- From: SESSION-20261118-001
- To: （移交目标，接管前为 pending）
- Status: PREPARING | COMPLETED
- 时间：各阶段时间戳
- 阶段 A1 记录：PREPARING 记录写入 product-docs 并 Push 的结果；各仓库基线表（Repository / Branch / Base Commit SHA（注明获取方式）/ 初始工作区状态 / 初始 Push 状态）；情况 B 获用户授权时的领先提交登记（Ahead Commit SHA 列表 / 每个 Commit 的 Message / 授权依据，注明为本次 Transfer 既有提交而非 A2 WIP Commit）
- 阶段 A2 记录：逐仓库 WIP Commit、Push 结果（success/failed/pending）、**目标 Commit SHA（远端验证后，完整 40 位）**、每次 product-docs 进度持久化结果。**Branch 不在此重复登记**：A2 操作一律继承该仓库 A1 记录的 Branch（规则 H-13 P4）
- 阶段 B 记录（**写入 B Commit 内**）：Task Owner 变更、product-docs 最终推送结果、原 Session 置 TRANSFERRED 的确认、**最终 Commit SHA = `SELF`**（B Commit 无法写入自身 SHA）、**强制 message 原文**、**Pre-Commit（P1~P12）校验结果**；Post-Commit 结果此处只能写「待审计」（规则 H-13）
- Post-Commit 审计记录（**B Commit 之后由独立 docs Commit 追加**，不并入 B Commit）：实际 B Commit SHA（完整 40 位）、Q1~Q8 逐项结果、验证时间、证据位置（规则 H-13）
- 恢复备注：中断时已完成/未完成步骤（追加式恢复日志，按 H-10 核实）
```

模板见 `templates/handoff.md`。

---

## 4. Transfer 两阶段协议（含持久化顺序）

**持久化原则（规则 H-09）**：PREPARING 记录必须先于代码仓库操作写入 product-docs 并**推送到远端**（含各仓库 Base SHA 基线），保证原电脑中断后任何其他电脑都能从远端读取 Transfer 进度并恢复；A2 期间每完成一个仓库即尝试持久化进度以缩小故障窗口（H-10）；阶段推进的每一步都以“远端可读的 product-docs 记录 + Git 远端可验证事实”为锚点。

### 阶段 A1：建立 PREPARING 记录（先持久化，含基线）

1. 停止当前 Session 的代码修改。
2. 分配 Transfer ID（`TRANSFER-NNN`，Feature 内递增；**恢复已有 PREPARING 记录时严禁新建 ID**，见规则 H-04）。
3. 对每个相关代码仓库采集并记录基线信息：**Repository、Branch、Base Commit SHA、初始工作区状态、初始 Push 状态**（情况 B 获用户授权时另含领先提交登记，见下）。Base SHA 获取必须按 **H-11**：
   - 先检查仓库实际 remote 配置（**不假设远端名一定是 `origin`**），确认目标远端分支存在，检查远端可达（`git ls-remote <remote>` 返回有效结果）。
   - **用明确 refspec Fetch 对应远端分支**：`git fetch <remote> +refs/heads/<branch>:refs/remotes/<remote>/<branch>`，更新后续比较**实际使用**的 Remote Tracking Branch（与 Resume 的 fetch 方式一致）；refspec 中的 `+` 仅用于更新本地 Remote Tracking Branch，**不代表允许 Push 强制覆盖远端**（规则 G-05 / H-06 约束不变）；后续比较一律使用本次 fetch 更新后的 `<remote>/<branch>`。或用 `git ls-remote <remote> <branch>` 获取**真实远端 SHA**——此时必须直接使用其返回的真实 SHA，**不得混用旧 Tracking Branch**。**不得直接把可能过期的本地 Remote Tracking Branch（`@{u}`）SHA 当作最新远端基线**。fetch 失败、远端分支不存在或 SHA 无法确认时停止，不得进入 A2。
   - 核对本地 HEAD 与远端真实 SHA 的关系，按四种情况处理：
     - **情况 A：本地 HEAD == 远端真实 SHA**：正常基线，可继续 A1。
     - **情况 B：本地 HEAD 领先远端真实 SHA**：本地存在远端尚未包含的提交。**不得简单视为“已推送”**——必须先识别全部领先提交：提交数量、每个 Commit SHA、Commit Message、Commit Diff，及其与当前 Session / 当前 Task 的归属关系。处理规则：
       1. 存在用户已有提交、来源不明提交或无法确认归属的提交：**停止并请求用户处理**。
       2. 所有领先提交都能证明属于当前 Session 的当前 Task 时，也**不得直接 Push**。
       3. 必须向用户列出具体的领先 Commit SHA、数量、Message 和简要内容，取得用户**对这些具体提交纳入本次 Transfer 并推送的明确授权**。用户对 Transfer 的一般请求**不构成**对所有本地领先提交的自动 Push 授权。
       4. 未取得授权，不得 Push 这些领先提交，不得进入会推送这些提交的 A2 操作。
       5. 用户明确授权后，必须在远端 PREPARING Transfer 记录中登记：Ahead Commit SHA 列表、每个 Commit 的 Message、用户授权记录或授权依据，并注明这些提交属于本次 Transfer 的**既有提交**（A1 之前已存在于本地），**不是本次 A2 新生成的 WIP Commit**。
       6. 后续 Push 必须遵循既有 Transfer 协议（A1 → A2 → B 阶段顺序与规则不变），**不得 force push**。
     - **情况 C：本地与远端分叉**：**停止**，不得自动 merge/rebase/reset/覆盖任一侧（规则 H-06）。
     - **情况 D：远端状态不明确**：**停止**，不得用过期 Remote Tracking Branch 推断真实远端基线。
   - 确认基线后，Base SHA = 远端真实 SHA（记录时注明具体获取方式：refspec fetch 或 ls-remote）。基线无法确认时**不得进入 A2**。
4. 在 handoff.md 中创建 Transfer 记录：Transfer ID、From、To（pending）、Status = PREPARING、各仓库基线表（§3 字段）。
5. Commit 并 **Push product-docs 到远端 Feature 分支**。此 Push 失败时不得开始任何代码仓库操作，Transfer 停留在仅本地状态可重试。

### 阶段 A2：代码仓库 WIP Commit 与 Push（逐仓库登记 + 即时持久化）

逐仓库执行，**每完成一个仓库就尝试持久化 product-docs 进度**，缩小“代码已 Push 但进度未持久化”的故障窗口：

对每个相关代码仓库：

**Branch 的权威来源（规则 H-13 P4）**：A2 的 WIP Commit 与 Push 一律作用于该仓库 **A1 记录的 Branch**；A2 记录**不重复登记 Branch**，避免出现「A1 / A2 两个 Branch 字段」互相漂移。Snapshot 的 Branch 列与 **A1 记录**比较，**不得**与调用方临时传入的分支比较。

1. 执行 WIP Commit（如有未完成修改，消息格式见 `git-workflow.md`）。
2. Push 该代码仓库到对应 Feature 分支。
3. **验证远端实际 SHA**（`git ls-remote` / `git fetch` 后核对目标 SHA 存在于远端分支）。
4. 更新该仓库在 Transfer 记录中的：Push 结果（success / failed / pending）、**目标 Commit SHA**（远端验证后的实际 SHA）。
5. 尽可能立即将更新后的 product-docs Commit 并 Push（使本仓库进度远端可见）。

**product-docs 进度 Push 失败的处理（规则 H-10）**：

- 不得宣称进度已持久化；本地记录保留。
- 代码仓库侧已验证成功的事实不回滚。
- 新电脑恢复时，依据 A1 记录的 **Base SHA** + 远端实际 SHA + WIP Commit 信息核实每个仓库的操作是否成功：只有能明确证明（远端分支包含目标 SHA 且与 Base SHA 关系可解释）时才可跳过该仓库；**无法确认时停止，报告用户，不得猜测、不得重复覆盖**。

### 阶段 B：COMPLETED（确认，最终状态作为单一 Commit 原子持久化）

**前置条件：所有相关代码仓库 Push 全部成功，且进度已持久化到远端 product-docs（以远端实际状态验证，见规则 H-05）。**

**核心原则（规则 H-12）**：B 阶段的最终状态变更（Task Owner、Transfer COMPLETED、原 Session TRANSFERRED、Git Snapshot 最终 SHA）必须作为**同一个最终 product-docs Commit** 的内容一次性提交并 Push；**远端确认包含该 Commit 后，最终状态才生效**。Push 失败时远端权威状态仍为 PREPARING + 原 Session ACTIVE，不得出现“远端 COMPLETED 但原 Session 仍 ACTIVE”的不一致状态。

步骤：

1. **本地准备最终变更**（尚未 Push，远端权威状态仍为 PREPARING + ACTIVE）：
   - Task Owner → `pending-transfer` 或约定接管方（`tasks/TASK-NNN.md`）。
   - Transfer Status → COMPLETED（`handoff.md` Transfer 记录）。
   - 原 Session → TRANSFERRED（`sessions/SESSION-ID.md`，**本地标记，Push 成功后才远端生效**）。
   - Git Snapshot → 最终 SHA（各仓库目标 SHA）。
   - Handoff §1 当前现场快照同步刷新。
2. **将以上全部变更作为同一个 product-docs Commit**（消息如 `docs(FEATURE-NNN): transfer TRANSFER-NNN completed`）。
3. **Push 该最终 Commit 到 product-docs Feature 分支**。
4. **远端确认**：fetch 后核对远端 product-docs 分支包含该最终 Commit SHA。
   - **确认包含 → 向用户报告 Transfer 成功**（此时远端权威状态 = COMPLETED + TRANSFERRED，一致）。
   - **Push 失败或远端未确认 → 按失败处理**（见下）。

**B 阶段 Push 失败处理（规则 H-12）**：
- 远端权威状态仍为 **PREPARING**，原 Session 远端权威状态仍为 **ACTIVE**（不得伪装 COMPLETED）。
- 保留本地未推送的最终变更（不丢弃）。
- 恢复时**继续原 Transfer ID**（规则 H-04），**不重复代码仓库 Push**（代码侧已成功，按 H-05 远端 SHA 验证跳过），只重试 product-docs 最终 Commit 推送。
- 不得出现远端 COMPLETED + 原 Session ACTIVE 的不一致状态——因为 COMPLETED 与 TRANSFERRED 在同一 Commit，要么都生效要么都不生效。

### 失败与恢复

**规则 H-03**：任一仓库 Push 失败（含 product-docs 推送失败）时，Transfer 保持 `PREPARING`，远端 product-docs 中已记录的进度（基线 + 已完成仓库）允许**任何电脑**从中断处恢复；**不得伪装成交接成功**，原 Session 保持 ACTIVE（可重试 Transfer）。B 阶段最终 Push 失败时同样保持 PREPARING（规则 H-12）。

**规则 H-04（恢复原有 Transfer，不得覆盖）**：PREPARING 中断后恢复（本机或其他电脑）时：
1. 先 fetch 并读取远端 product-docs 中的 Transfer 记录，**继续原 Transfer ID**；
2. 在原记录中追加恢复时间、核实结果，不得删除或覆盖原有阶段记录，不得伪造新的完成状态；
3. 对每个仓库按 H-10 核实：远端实际 SHA 与 A1 Base SHA / 记录目标 SHA 比对，明确成功则跳过，无法确认则停止报告用户；
4. 只有用户在本 Feature `decisions.md` 明确批准放弃，才可在原 Transfer **追加** `- 作废: CANCELLED` 注解并开启新 ID。作废不是第三个状态：原 `Status` 保留实际历史值，不删除原阶段记录。
   - **共同门槛**：独立核对 Feature/Task/From、当前 Owner、所有原写入环境已停止开发写入的用户确认（确认人/时间/环境/依据）、本地与远端 Git 事实。授权绑定原 Transfer、原 Session、观察到的 Owner/docs tip、恢复范围及拟用的新 Session/Transfer。同一 Task 的多次恢复授权按 **Task + 原 Transfer** 唯一绑定，历史 Decision 保留；同一组合缺失/多条/关键字段不一致则 STOP，不选“最新一条”或覆盖旧授权。未知身份/版本、外来 Owner、竞争写者、Q7 unknown/history_anomaly → STOP；Decision 不能替代事实或授权 Q7/Q8。
   - **已 Push 的缺陷 B**：必须从真实完整 B SHA、A1/阶段进度和不可变内容独立绑定原 Task/Session/Transfer，并确认目标远端分支包含 B。追加原因、实际 B SHA、授权与时间；旧 B 不 amend/revert/删除/force push，旧字段只追加说明。Q4 导致 Status 错误时保留该历史文本，不伪改 COMPLETED。
     - 原 Session **TRANSFERRED**：同一 docs Commit 内将已核实的 `pending-transfer` 或原 Session Owner 释放为空（T-08，Task 状态不变），原 Session 保持 TRANSFERRED，仅可追加禁止写入备注；持久化确认后按 H-14/T-16 认领。
     - 原 Session **ACTIVE**：不能套用 T-16，也不能改成 TRANSFERRED。仅由**原 Session 本人**在完整原现场执行 S-07 Close；同批记录包含真实 Close/Checkpoint/Handoff（product-docs PENDING）、作废与 Owner 释放。原 Session CLOSED 后按 T-15/S-08 在完整原现场 normal-reclaim，再开启新 Transfer；不让新 Agent 代 Close（S-02），不以此绕过跨电脑 Transfer。
     - 原已 **CLOSED**：先核实真实 Close、最新完整现场与合法释放，再 normal-reclaim。PAUSED/BLOCKED 只可在 S-05 全部成立时由原会话恢复 ACTIVE 后正常 Close；不能直改 CLOSED。原会话不可用或未知 → STOP。
   - **无 B 的 PREPARING 放弃**：先确认远端与原本地没有 B（远端无 B 不代表本地无 B），盘点 A1/Base/A2 目标、实际 branch/SHA/Push 与文档进度持久化。注解记录“B 未创建（不适用）”，**不在 B SHA 字段填假 SHA/SELF**；保留 PREPARING、所有阶段/部分 Push 事实和合法原 ACTIVE/Owner，刷新当前 Snapshot 为 PENDING。用户可让原会话继续，或随后由原会话合法 Close 后 normal-reclaim。若本地已有未 Push B，按 H-12/D-12 的未生效 B 分支处理，不能冒称无 B；本地情况未知即 STOP。
   - **持久化/重试**：状态记录本地完成不等于已 Push；远端包含对应 docs Commit 后才能宣称生效/供他机认领。重复执行先读授权、作废/Close/Owner、已有新 Session/Transfer 与实际 Git；已生效只确认，未持久化只补同一操作，冲突/远端未知 STOP。不重建 B、不再次释放已被其他 Session 认领的 Owner。不引入锁/跨仓库事务，须核实单写者窗口。

**规则 H-14**（不是 normal-reclaim，也不是 Resume）。

**规则 H-14（Transfer 作废后的恢复性认领 `transfer-cancel-reclaim`，不新增任何状态）**：

本规则只适用于 D-12 路径 A 中**可独立绑定的已 Push B**已作废、原 Session **TRANSFERRED**、Task Owner 已释放的分支。B 中 Status 因 Q4 错记 PREPARING 时保留历史值；完整 B/身份/远端证据仍必须成立。无 B 的 PREPARING 放弃不适用本规则。此时 normal-reclaim 不成立（要求原 Session CLOSED，规则 T-15），Resume 也不成立（要求有效 COMPLETED，§5 校验 1）。恢复必须走本规则：

1. **前置条件（全部满足，缺一即停止）**：
   - 最近 Transfer 记录含 `- 作废: CANCELLED`，且其中登记的 B Commit SHA 为**完整 40 位**；
   - 原 Session 状态 = `TRANSFERRED`（ACTIVE / PAUSED 一律停止：双写风险；不存在 / 无法确认 → 请求用户）；
   - Task 状态 ∈ {`IN_PROGRESS`, `BLOCKED`} 且 **Owner 为空**；
   - `decisions.md` 存在本 Task 的恢复授权：授权人、时间、Task ID、被作废 Transfer ID、新 Session ID、恢复范围；
   - 新 Session ID 已按 S-01 查重，且无其他 ACTIVE Session 声明同一 Task 的 Owner。
2. **认领动作**：按 T-08 将 Owner 写为新 Session ID；Task 变更记录注明 `transfer-cancel-reclaim`、被作废 Transfer ID、原 Session ID。**Task 状态不变**（不回退 READY，不新增状态）。
3. **新 Transfer**：必须使用**新 Transfer ID**（Feature 内递增），从 A1 重新开始；创建前以新强制 message 在目标分支精确枚举应无候选，ID/记录已占用或消息碰撞 STOP，不借用旧 B、不静默换 ID；A1 记录增加 `- Supersedes: TRANSFER-NNN（CANCELLED）` 引用旧记录，**旧记录原样保留**（只允许追加）。
4. **旧 B 不得成为新 SELF**：S3 用**新 Transfer ID** 构造强制 message，旧 B 的 message 天然不匹配；S4 仍要求候选数恰好为 1。新 Transfer 的任何记录值（Base / 目标 SHA / Snapshot 行）**不得复用旧 B 的字段**，必须重新采集与验证。
5. **三条路径互斥**：normal-reclaim（原 Session合法 CLOSED且完整现场）／Resume（有效 COMPLETED 且未作废）／transfer-cancel-reclaim（原 TRANSFERRED、可绑定已 Push B已作废）前置条件互不重叠，变更记录中的来源字段必须可区分，**不得互相替代**。

**规则 H-05（幂等与远端验证）**：重复执行同一 Transfer 时，先检查当前状态：
- **首先检查作废注解**：已作废的原 ID 不再恢复（即使 Status 仍 PREPARING）；只确认历史或按 H-04/H-14 的合法分支开启新 ID。
- 已 COMPLETED（以远端 product-docs 为准）：不重复执行各阶段，只输出确认信息；不得重复改写 Owner 或再次变更 Session 状态。
- PREPARING：对记录中每个仓库先 `git fetch` 并核对**远端分支实际 SHA** 与 A1 记录的 **Base SHA**、记录目标 SHA 的关系——能明确证明该仓库操作已成功（远端包含目标 SHA 且可达自 Base SHA）时**跳过不重做**；只补做 failed / pending 的仓库和未完成的 product-docs 推送；**无法确认时按 H-10 停止报告用户，不得猜测或重复覆盖**。
- 幂等性以 Transfer 记录 + Git 远端实际状态双重验证为准。

**规则 H-10（A2 进度持久化失败时的核实，不得猜测）**：A2 期间 product-docs 进度 Push 失败时，进度未持久化但代码仓库可能已成功；恢复时对每个仓库用 A1 的 Base SHA + 远端实际 SHA + WIP Commit 信息核实，只有明确证明成功才可跳过，无法确认即停止并报告用户。本规则不引入数据库、分布式事务或锁服务，仅依赖 Git 远端可验证事实 + product-docs 记录。

**H-10 核实细则（WIP Commit 识别）**：

- 场景：原电脑可能已完成代码仓库 Push，但 product-docs 进度尚未持久化；新电脑读取远端 PREPARING 记录时，可能只有 A1 的 Base SHA，没有本次 WIP Commit SHA。
- 核实方法：从该仓库 A1 记录的 **Base SHA** 起，检查远端分支在 Base SHA 之后新增的提交，结合 **WIP Commit Message**（格式 `wip(TASK-NNN): checkpoint before session transfer`，见 `git-workflow.md` 规则 G-04）、提交内容（diff）与远端实际 SHA 综合判断。
- 判定成功（可跳过）的条件**同时满足**：(1) 能明确证明目标提交属于本次 Transfer（Commit Message 匹配本次 Task、提交内容与 Handoff 记录的未完成工作一致）；(2) 远端分支包含该目标提交；(3) 目标提交可由 Base SHA 可达。
- **必须停止并请求用户确认**的情形：Base SHA 之后有多个无法区分归属的提交；不能明确证明目标提交与本次 Transfer 的关系；远端分支已分叉（出现非本次 Transfer 的提交）；Base SHA 在远端已不存在。
- 不得猜测、不得重复覆盖、不得 force push。

**H-10 与 A1 已授权领先提交（Ahead Commits）的兼容**：

- 场景：A1 情况 B 中用户已授权的本地领先提交已随 A2 Push 一起推送，且已按 A1 规则登记在远端 PREPARING Transfer 记录中（Ahead Commit SHA 列表、Message、授权记录）。
- 恢复核实时，允许依据 PREPARING 记录中已登记的 SHA、Message、Diff 和授权记录识别这些**既有提交**，并与本次 A2 生成的 WIP Commit 区分处理。
- 判定某个已登记领先提交“已成功推送”的条件**同时满足**：(1) 远端分支包含该提交；(2) 该提交可由 A1 Base SHA 到达；(3) 提交 SHA 与 PREPARING 记录中登记的授权 SHA **完全一致**。**不得仅凭 Commit Message 相似就认定成功**。
- 出现以下情形必须**停止并请求用户确认**：Base SHA 之后出现未登记的新提交、无法证明归属的提交、额外分叉、或提交 SHA 与 PREPARING 记录登记不一致。
- 本兼容规则**不放宽** H-10 对 WIP Commit 的原有判定条件（三条件同时满足、不猜测、不重复覆盖、不 force push）。

**规则 H-11（Base SHA 获取方式，不得用过期 Tracking Branch）**：A1 采集 Base SHA 时：先检查仓库实际 remote 配置（**不假设远端名一定是 `origin`**）、确认目标远端分支存在；fetch 必须使用明确 refspec（`git fetch <remote> +refs/heads/<branch>:refs/remotes/<remote>/<branch>`，与 Resume 一致）以更新后续比较**实际使用**的 Remote Tracking Branch，后续比较一律使用本次 fetch 更新后的 `<remote>/<branch>`；refspec 中的 `+` 仅用于更新本地 Remote Tracking Branch，**不代表允许 Push 强制覆盖远端**（规则 G-05 / H-06 约束不变）。或用 `git ls-remote` 获取真实远端 SHA——此时必须直接使用其返回的 SHA，**不得混用旧 Tracking Branch**；不得直接使用可能过期的本地 Remote Tracking Branch（`@{u}`）SHA。Base SHA 记录时必须注明具体获取方式（refspec fetch / ls-remote）。fetch 失败、远端分支不存在、远端不可达、本地与远端分叉或 SHA 无法确认时停止，不得建立 PREPARING 记录、不得进入 A2。Base SHA、目标 Commit SHA（A2 记录）、远端实际 SHA（Resume 核对）三者语义：Base SHA = 操作前远端基线；目标 SHA = WIP Push 后远端验证的实际 SHA；远端实际 SHA = Resume 时 fetch 后远端的当前 SHA，须包含目标 SHA。**不得将 Base SHA 与 Resume 时的远端实际 SHA 混为一谈**。

**规则 H-12（B 阶段最终状态原子持久化，不得出现不一致）**：B 阶段的 Task Owner=pending-transfer、Transfer=COMPLETED、原 Session=TRANSFERRED、Git Snapshot=最终 SHA 必须作为**同一个 product-docs Commit** 提交并 Push；**远端确认包含该 Commit 后最终状态才生效**。Push 失败时远端权威状态保持 PREPARING + 原 Session ACTIVE，保留本地未推送变更，恢复继续原 Transfer ID、不重做代码仓库 Push（H-05）。COMPLETED 与 TRANSFERRED 同 Commit，确保不出现“远端 COMPLETED + 原 Session ACTIVE”的不一致状态。**该 Commit 的内容一致性与可定位性由规则 H-13 的 Pre-Commit / Post-Commit 校验保证**。

**规则 H-13（B 阶段 Git Snapshot 一致性校验：Pre-Commit 与 Post-Commit 两段）**：B 阶段的最终状态既要内容正确，也要**在事后能被唯一定位**。这两件事发生在不同时间点，校验对象不同，**不得合并成一次检查**：

- **Pre-Commit Validation** 在创建 B Commit **之前**执行，校验对象只能是**暂存区内容**与**预期 message 字符串**（此时真实 Commit 尚不存在，无法检查 Commit 对象本身）。
- **Post-Commit Validation** 在 B Commit 创建并 Push **之后**执行，校验对象是**真实 Commit**。
- **Post 结果无法写入 B Commit**：Q1 的 B SHA 与 Q1~Q8 的结果都只能在 Commit 之后产生，因此它们**不属于 B Commit 的内容**，只能写入 B Commit 之后独立的审计 Commit（见「Post-Commit 审计记录」）。任何要求「把 Post 结果写进 B Commit」的表述都是自相矛盾的，一律以本条为准。

**适用范围（`SELF` / `PENDING`）**：

- `SELF` 只在 **Transfer 完成态**（最近一条 Transfer 记录为 COMPLETED，且本快照与该记录的 B Commit 同属一次提交）下有效，定位走 S1~S10。
- 其余快照（A1 PREPARING、Checkpoint、Close）product-docs 行一律写 `PENDING`；`PENDING` 没有定位流程，也不构成交接凭据。

#### Pre-Commit Validation（创建 B Commit 前，P1 ~ P12）

| 编号 | 校验项 | 不通过处理 |
|---|---|---|
| P1 | 所有相关代码仓库 Push 均已成功，且 A2 记录的**目标 Commit SHA**已按 H-05 用远端实际状态验证 | 停止，不创建 B Commit（前置条件不满足，回到 A2） |
| P2 | 每个代码仓库行的 Commit 列是**完整 40 位十六进制 SHA**（不接受短 SHA、分支名、`HEAD`、`SELF` / `PENDING`、占位符）；仓库对象格式必须为 `sha1`（`git rev-parse --show-object-format`） | 停止，修正 Snapshot 后重做 P1 起校验 |
| P3 | 每个代码仓库行的 Commit 列与 A2 记录的该仓库目标 SHA **逐字符一致** | 停止（这是 B-08 漂移的拦截点），修正后再提交 |
| P4 | 每个代码仓库行的 Branch 列与**该仓库 A1 记录的 Branch** 逐字符一致（**Branch 的唯一权威来源是 A1**；A2 操作继承 A1 Branch，A2 记录不单列 Branch；**不得用调用方传入的目标分支代替记录值**） | 停止 |
| P5 | 每个代码仓库行的 Push Status 为 `pushed` | 停止 |
| P6 | product-docs 行的 Commit 列是**字面量 `SELF`**（不得写 HEAD、短 SHA、自身 SHA、`PENDING` 或占位符） | 停止，改为 `SELF` |
| P7 | product-docs 行的 Branch 列等于本次 B Commit 将要推送的目标分支 | 停止 |
| P8 | 本次 B Commit 的**预期 message 字符串**严格等于 `docs(FEATURE-NNN): transfer TRANSFER-NNN completed`（`FEATURE-NNN` / `TRANSFER-NNN` 为本次实际 ID，不得改写、不得附加前后缀） | 停止，纠正 message 后再提交 |
| P9 | 暂存区文件集合（`git diff --cached --name-status`）**恰好等于允许集合**：`<feature-dir>/handoff.md`、`<feature-dir>/tasks/TASK-NNN.md`、`<feature-dir>/sessions/SESSION-XXX.md`（`<feature-dir>` = `features/[<group>/...]FEATURE-NNN-<slug>`）。**不得多、不得少；出现 `D`（删除）或 `R`（重命名）一律不合格**。只检查「三类文件存在」不足以证明「没有混入额外文件」 | 停止，剔除额外文件或补齐缺失文件 |
| P10 | `git ls-files -u` 输出为空（Index 无未解决的 stage 1/2/3 冲突条目） | 停止，先解决冲突再提交 |
| P11 | 用 `git show :<path>` 读取**暂存区 stage-0 内容**（不是工作区内容）核对：Transfer 记录 Status = COMPLETED，且该记录的 `From` = 原 Session ID。**读取失败（无 stage-0 条目）即视为不通过** | 停止。**必须读暂存区**：工作区已改但忘记 `git add` 时，工作区内容正确而提交内容缺失，只看工作区会漏检 |
| P12 | 用 `git show :<path>` 读取暂存区 stage-0 内容核对：原 Session Status = TRANSFERRED，Task Owner = `pending-transfer`（或约定接管方） | 停止 |

任一 P 项不通过 → **不得创建 B Commit**，向用户报告具体失败项与修正建议。

#### Post-Commit Validation（B Commit 创建并 Push 后，Q1 ~ Q8）

| 编号 | 校验项 | 不通过处理 |
|---|---|---|
| Q1 | Commit 创建后**立即**执行 `B_SHA=$(git rev-parse HEAD)` 并单独保存；**捕获时点必须在 Commit 之后、任何其他操作之前**。此后所有 Post 校验与审计记录一律使用该 `B_SHA`，**不得再使用 `HEAD`**（后续任何提交、切分支、fetch 都可能改变 HEAD） | 停止报告 |
| Q2 | `git log -1 --format=%s <B-SHA>` 严格等于 P8 的强制 message | 见下「Post 失败处理」 |
| Q3 | `git diff-tree --no-commit-id --name-status -r <B-SHA>` 的文件集合**恰好等于** P9 的允许集合（不得多、不得少、不得出现 `D` / `R`）。**「只包含最终变更」必须落到可枚举的路径集合，不能靠目视判断** | 见下 |
| Q4 | 用 `git show <B-SHA>:<path>` 核对：Transfer Status = COMPLETED 且 `From` = 原 Session ID | 见下 |
| Q5 | 用 `git show <B-SHA>:<path>` 核对：原 Session Status = TRANSFERRED、Task Owner 符合移交预期 | 见下 |
| Q6 | 该 Commit 中 product-docs 行 Commit 列仍为 `SELF`（**不得回填成自身 SHA**，否则自我指涉被破坏） | 见下 |
| Q7 | 按下方「Q7 四态判定」执行，**不得把「无法验证」当作「未 Push」** | 见下 |
| Q8 | 按 S1 ~ S10 定位，返回的 SHA **必须等于 Q1 捕获的 `B_SHA`**。仅证明「能返回一个候选」不合格——那只能说明定位器定位到了它自己选的对象 | 见下 |

**Q7 四态判定（按下列顺序机械判定，不得跳步，不得用 `merge-base` 单一返回值代替分类）**：

设 `<ref>` = `refs/remotes/<remote>/<branch>`（**本次 fetch 更新后的** Remote Tracking Branch），`B_SHA` = Q1 捕获值。

1. `git ls-remote <remote> refs/heads/<branch>` 非零退出 → **unknown**（远端不可达 / 认证失败 / 网络中断）。
2. 该命令成功但输出为空 → **history_anomaly**（远端引用不符合预期：目标分支不存在）。
3. `git fetch <remote> +refs/heads/<branch>:<ref>` 失败 → **unknown**。
4. fetch 成功但 `<ref>` 无法解析为 commit，或其 SHA 与第 1 步 `ls-remote` 返回值不一致 → **history_anomaly**（tracking ref 未被本次 fetch 更新）。
5. `git cat-file -e <B_SHA>^{commit}` 失败 → **history_anomaly**（无法解释 B 与远端的历史关系）。
6. `git merge-base <B_SHA> <ref>` 失败 → **history_anomaly**（无共同祖先）。
7. `git merge-base --is-ancestor <B_SHA> <ref>` 返回 0 → **contained**。
8. `git merge-base --is-ancestor <ref> <B_SHA>` 返回 0（远端是 B 的祖先，即可解释的「确实没推上去」）→ **not_contained**。
9. 其余（双方各有远端独有 / 本地独有提交）→ **history_anomaly**（历史分叉）。

| 状态 | 结论与处理 |
|---|---|
| **已包含（contained）** | 通过，进入 Q8 |
| **确认未包含（not_contained）** | 远端分支可达、历史关系可解释（远端是 B 的祖先），但确实不含该 Commit → 视为 B 阶段 Push 未完成 → 按 H-12：远端权威仍 PREPARING + ACTIVE；保留本地 Commit；**只重试推送，不重建、不 amend** |
| **无法验证（unknown）** | fetch 失败、远端不可达、认证失败、网络中断等 → **远端状态未知**。不得断言 PREPARING，也不得宣称成功。停止并向用户报告「远端状态未知」，保留本地 Commit，稍后重新执行 Q7；**在获得确定结论前不得写审计记录、不得宣称完成** |
| **远端历史异常（history_anomaly）** | 远端引用缺失 / 未被本次 fetch 更新 / 无共同祖先 / 历史分叉 / B 无法解释 → **STOP，交用户裁决（H-06）**：**不得自动 Push、不得 force push、不得自动 merge / rebase / reset**；报告远端引用 SHA、`B_SHA`、`merge-base` 结果与判定依据 |

> 判定必须**先确认远端引用真实存在**（第 1~4 步），再判断祖先关系；**仅凭 `merge-base --is-ancestor` 返回非零就断言「未包含」是不合格的判定**。

#### Post-Commit 审计记录（B Commit 之后独立提交）

Post 结果**不写入 B Commit**（物理上不可能）。写入方式：

1. B Commit Push 且 Q1~Q8 全部通过后，在 `handoff.md` 的阶段 B 记录下追加「Post-Commit 审计记录」小节：`B Commit SHA`（40 位）、Q1~Q8 逐项结果、验证时间、证据位置。
2. 该修改作为**独立 docs Commit** 提交并 Push，message 为 `docs(FEATURE-NNN): transfer TRANSFER-NNN post-audit`。
3. **审计 Commit 不是 B Commit，不参与 H-12 的原子性**：H-12 的「原子」只约束最终状态（Owner / COMPLETED / TRANSFERRED / Snapshot），这些仍在 B Commit 内一次成型。审计记录缺失**不改变** Transfer 已生效的事实。
4. 审计记录**不能替代验证**：Resume 必须独立重算 Q2~Q6（见 §5 校验 8），不得仅凭审计记录宣称通过。审计记录只是事后可追溯的证据，不是授权凭据。
5. 审计 Commit Push 失败时：不重做 B 阶段，不修改 B Commit；记录为「审计未持久化」，下次 Resume 前的复验会覆盖同等检查。

#### SELF 定位流程（S1 ~ S10）

`SELF` 的解析必须可复现、可唯一定位，**禁止任何近似替代**（HEAD、最近一次提交、最后修改 `handoff.md` 的提交、时间上最接近的提交）。Resume 校验 5 与 Post-Commit Q8 均使用本流程。

- **S1**：确认远端配置与目标分支（**不假设远端名一定是 `origin`**），用明确 refspec fetch 目标分支，更新本次比较实际使用的 `<remote>/<branch>`。同时**从 Handoff 所在路径推导 `FEATURE_DIR` 与 `FEATURE_ID`**（`features/[<group>/...]FEATURE-NNN-<slug>/handoff.md` → `FEATURE_DIR` 与 `FEATURE-NNN`）。
- **S2**：读取 Handoff 中最近 Transfer 记录的 Transfer ID 与 `From`；**核对 `FEATURE_ID` 与 Handoff 所在目录一致**（防止把别的 Feature 的 Transfer 记录当成本 Feature 的）。Branch 必须拆成三条**互不替代**的校验，且失败原因可区分：
  1. **product-docs 行**：Snapshot Branch 必须等于 S1 实际 fetch 的目标分支（对应 P7）。失败 → `s2_product_docs_branch_mismatch`。
  2. **每个代码仓库行**：Snapshot Branch 必须等于**该仓库自己**的 A1 Branch，逐字符一致（对应 P4）。失败 → `s2_repo_branch_mismatch`。
  3. **禁止**：不得拿 product-docs 的目标分支与代码仓库的 A1 Branch 比较；不得拿一个代码仓库的 Branch 代替另一个代码仓库的 Branch；不得因为 A1 Branch 正确就跳过 Snapshot Branch 的比较。两类失败的成因不同（前者是提交目标错，后者是记录漂移），不得合并成同一个不可区分的结果。

  **先判作废**：若最近 Transfer 记录含 `- 作废: CANCELLED`，立即 STOP（`s2_transfer_cancelled`），**不得**继续枚举候选——该记录不是有效交接凭据（H-14 第 3 条）。

  任一不一致 → STOP。
- **S3**：用 `FEATURE_ID` + `TRANSFER_ID` 构造期望 message，在目标分支上按**精确相等**枚举候选（`--grep` 只可作粗筛，**精确相等**才是判定依据；**不得在命令里硬编码具体 ID**）：

  ```bash
  FEATURE_ID="<从 handoff 路径推导>"
  TRANSFER_ID="<从最近 Transfer 记录读取>"
  EXPECTED_MESSAGE="docs(${FEATURE_ID}): transfer ${TRANSFER_ID} completed"
  git log <remote>/<branch> --format='%H%x09%s' \
    | awk -F'\t' -v m="$EXPECTED_MESSAGE" '$2 == m { print $1 }'
  ```

  若 message 中的 Feature ID 与实际不符（例如本 Feature 是 FEATURE-002、message 写的是 FEATURE-001），则**候选数为 0 → STOP**，不得放宽匹配。
- **S4**：候选数**必须恰好为 1**。0 个 → STOP（报告「无法定位 SELF 承载 Commit」）；≥2 个 → STOP（报告候选 SHA 列表，交用户裁决）。**不得取最新一个凑数**。
- **S5**：读取该候选 Commit 中的 `<FEATURE_DIR>/handoff.md`（**路径必须用本次推导并确认唯一的 `<FEATURE_DIR>`，不得沿用候选 Commit 里的其他 Feature 路径**）；文件不存在 → STOP（说明命中的是别的 Feature）。核对：Transfer ID 与 S2 一致；该记录 Status = COMPLETED；`From` = 原 Session ID。
- **S6**：同一 Commit 中读取原 Session 文件，核对 Status = TRANSFERRED；读取 Task 文件核对 Owner = `pending-transfer` 或符合移交预期。
- **S7**：`git merge-base --is-ancestor <候选SHA> <remote>/<branch>` 成功，证明该 Commit 属于本次 fetch 后的远端目标分支。
- **S8**：该 Commit 中 Git Snapshot 的 product-docs 行 Commit 值为 `SELF`；代码仓库行为完整 40 位 SHA（自洽检查）。
- **S9**：解析结果 = 该候选的完整 40 位 SHA。
- **S10**：任一步失败 → STOP，按失败类别报告（无候选 / 多候选 / 内容不匹配 / 不在目标分支 / 记录不自洽）。**不得回退到 HEAD 或任何替代值**。

#### Post-Commit Validation 失败处理（D-12，已修订）

- **默认只报告，不自动修复**。不得自行 force push，不得自行追加 Commit 来「覆盖」失败结论。
- **Q7 = 确认未包含** → 按 H-12：远端权威仍 PREPARING + 原 Session ACTIVE；保留本地 Commit；恢复时继续原 Transfer ID，**只重试推送该 Commit**，不重建、不 amend、不重做代码仓库 Push。
- **Q7 = 无法验证** → 停止并报告「远端状态未知」，保留本地 Commit，稍后重试 Q7。**不得断言 PREPARING，也不得宣称完成**。
- **Q7 = 远端历史异常** → **STOP，交用户裁决（H-06）**：报告远端引用 SHA、`B_SHA`、`merge-base` 结果与判定依据；**不得自动 Push、不得 force push、不得自动 merge / rebase / reset**，也不得把该状态描述为「未包含」或「已推送」。
- **Q2 / Q3 / Q4 / Q5 / Q6 / Q8 失败（B Commit 内容或可定位性不合格）**：
  - **尚未 Push** → 丢弃本地 B Commit，修正后重跑完整 Pre（P1~P12）+ Post（Q1~Q8）。此时尚未生效，丢弃无副作用。
  - **已经 Push** → B Commit 已成为远端历史，**追加 Commit 无法修复它**（追加不改变 B 的内容，S1~S10 仍会定位到同一个 B）。只有两条路径：
    - **路径 A（作废重做，唯一覆盖 Q2~Q8 全部失败项的路径）**：按 **H-04 第 4 条**独立绑定并追加原实际 B/原因/授权/时间，按原 Session **真实状态**分流：TRANSFERRED 保持终态、合法释放后 H-14/T-16；ACTIVE 只能原本人合法 Close 后在完整原现场 T-15 认领；未知/不能合法 Close 则 STOP。新 ID 重采 A1 并检查 message 无已有候选，旧 B 永不成为新 SELF；不伪改缺陷状态。
    - **路径 B（用户逐项例外授权）**：用户在 `decisions.md` 按 §5 校验 8 的格式**逐项**记录授权（授权人、时间、Transfer、Q 编号、接受的具体缺陷、影响范围）。**该路径只对 Q3 有实际作用域**：Q2 / Q4 / Q5 / Q6 失败会使 S1~S10 无法定位该 B（候选枚举或内容校验失败），Resume 端表现为 Q8 失败，属 C 类，**不得授权**；**Q7 与 Q8 永不适用例外授权**。
  - **重验对象必须区分**：路径 A 经批准后产生的新 Transfer / 新 B，创建前执行完整 Pre（Index + 预期 message），创建后执行完整 Post。路径 B 接受的是**已存在且不可改写的旧 B**：按旧 B 的真实对象重新枚举 message、文件集合、内容与远端事实，执行完整 Post / Resume 前置校验；不对当前 Index 执行一个冒充旧 B 的 Pre，不补写旧 B 的 Pre PASS，不 amend，不创建同 ID 的第二个 B。旧 B 的 Q3 保留 FAIL + 精确例外凭据，其他检查必须实际通过；无法取得历史 Pre 执行证据时标 UNKNOWN / NOT RUN，而不是宣称当时通过。新/旧 B 的重验对象区分不变，路径 A 的真实生命周期按 H-04/H-14。
- **分类汇总（与 §5 校验 8 一致）**：

  | 失败项 | 类别 | 可否例外授权 | 只能走 |
  |---|---|---|---|
  | Q3 | A 内容完整性 | 可以（逐项凭据） | 路径 A 或 路径 B |
  | Q2 / Q4 / Q5 / Q6 | A 内容完整性（但会破坏可定位性） | 名义上属 A 类，**实际不可授权**（表现为 Q8 失败） | 路径 A |
  | Q7 `unknown` / `history_anomaly` / `not_contained` | B 远端状态 | **不可以** | 按对应状态重试 / STOP 交用户 |
  | Q8 | C 定位完整性 | **不可以** | 路径 A |
- **不提供 force push 路径**：H-06 对 Transfer 期间覆盖远端的禁止不变；D-12 **不包含** force push 选项。追加修正 Commit 只允许用于「补记审计记录」这类不改变 B 内容的场景，**不得用于修复 B Commit 本身**。
- **在用户裁决前**，该 Transfer 不得被 Resume 接管（Resume 端由 §5 校验 8 强制拦截，见下）。


**规则 H-06**：远端分支在交接期间发生变化（分叉，远端不包含记录 SHA 且有新提交）时，停止 Transfer，报告分叉详情，交用户处理；不得 force push，**不得通过覆盖远端来恢复**（见 `git-workflow.md`）。

**规则 H-07**：原电脑回归前必须确认旧 Session 已置 TRANSFERRED（不可复活），再执行 Workspace 同步（`workspace-management.md`），读取最新 Handoff 后创建新 Session 继续。本地有未提交修改、独有 Commit 或分支分叉时，同步停止并交用户处理。

**规则 H-08**：禁止已 TRANSFERRED 的旧 Session 自动恢复写入权限；双重写入风险由 Owner 校验 + Resume 认领规则共同防止。

---

## 5. Resume（接管）校验

新电脑 / 新 Session 执行 Resume 时必须逐项校验，任一失败即**停止接管**：

1. 最近 Transfer 状态为 COMPLETED，**且该记录没有 `- 作废: CANCELLED` 标注**。PREPARING 时拒绝接管；**已作废时同样拒绝接管**（`resume_transfer_cancelled`，见规则 H-14 第 3 条）——作废记录的 `Status` 仍为历史事实 `COMPLETED`，但**不是**有效交接凭据。
2. Task 状态允许接管（非 DONE / CANCELLED，Owner 符合移交预期）。
3. 当前 Session 拥有认领权限（新 Session ID 有效、无冲突 Owner）。
4. 本地 Git 工作区干净（不干净时停止，不得 `reset --hard`）。
5. 远端分支包含 Handoff Git Snapshot 记录的 Commit。**按记录值分流校验，任一为空即视为 Handoff 不完整并拒绝执行**：
   - **空值** → 拒绝执行（Handoff 不完整），不得跳过、不得用其他值顶替。
   - **product-docs 行 = `SELF`** → 仅当最近 Transfer 记录为 COMPLETED **且未标注作废**时有效；按规则 H-13 的 **S1~S10** 唯一定位承载该 Transfer COMPLETED 的 product-docs Commit，并校验该 Commit 属于本次 fetch 后的远端目标分支。**若最近 Transfer 非 COMPLETED 或已作废，`SELF` 无效，拒绝执行**。
   - **product-docs 行 = `PENDING`** → 表示该快照不是 Transfer 完成态快照（A1 PREPARING / Checkpoint / Close）。**拒绝执行**，并提示「请定位到 Transfer 完成态快照（B Commit）后再 Resume」。
   - **product-docs 行 = 其他任意值**（含短 SHA、`HEAD`、分支名、占位符）→ **非法值，拒绝执行**。
   - **代码仓库行 = `SELF` / `PENDING`** → **非法值，拒绝执行**（两者仅对 product-docs 行有效）。
   - **代码仓库行 = 其他值** → 必须是**完整 40 位十六进制 SHA**，且远端分支包含该 SHA；短 SHA 视为不完整，拒绝执行。
   - **远端历史异常** → fetch 后出现「引用缺失 / 引用未被更新 / 无共同祖先 / 历史分叉」（Q7 四态中的 `history_anomaly`）或远端不可达（`unknown`）时，**拒绝执行并报告**，不得把它当作「PREPARING」或「未推送」处理，不得自动 merge / rebase / reset。
   - **禁止回退**：任何情况下不得用本地 HEAD、远端分支 HEAD、「最近一次提交」、「最后修改 handoff.md 的提交」替代记录值。
6. 分支名与 Handoff 记录一致。
7. Handoff 完整（快照 + Transfer 记录齐全）。
8. **Post 条件独立复验（不信任审计记录；按三类性质分层处理）**：对第 5 项定位出的 B Commit **重新计算**，判定顺序**固定为 Q8 → Q7 → Q2~Q6**，不得调换（后一层的例外只有在前面全部成立时才有意义）：

   | 类别 | 项目 | 性质 | `decisions.md` 例外授权 | 失败时 |
   |---|---|---|---|---|
   | **C 定位完整性** | **Q8** | 该 Commit 能否被 S1~S10 **唯一**定位；是 A 类例外能否生效的前提 | **不允许** | STOP（`q8_not_located` / `q8_sha_mismatch`），只能走 D-12 路径 A |
   | **B 远端状态** | **Q7** | 远端**事实**，不会因授权而改变（四态见规则 H-13） | **不允许** | `unknown` → STOP 待重试；`history_anomaly` → STOP 交用户裁决；`not_contained` → 只重试推送 |
   | **A 内容完整性** | **Q2 / Q3 / Q4 / Q5 / Q6** | B Commit 的**内容**与预期不符，但 Commit 本身可确定 | 允许，**逐项**（每项一条记录，不得合并） | 无授权 → STOP；有完整逐项授权 → 仅该项放行 |

   - **Q8**：S1~S10 返回的 SHA 必须等于审计记录登记的 `B Commit SHA`。定位失败 → `q8_not_located`；两者不等 → `q8_sha_mismatch`。审计记录**整块缺失**时以本次独立定位结果为准，仍须核验 S1~S10、Q7、Q2~Q6 和当前 Task/Session/Owner；审计块存在但 SHA 为空、非法、重复或不一致一律拒绝，不能冒充缺失（审计缺失不改变 Transfer 已生效的事实），但**不得把审计记录里的「PASS」当作验证结果**。
   - **Q7** 必须为 `contained`。`unknown` / `history_anomaly` / `not_contained` 一律停止：**任何授权都不能把 `unknown` 或 `history_anomaly` 改成可接管**，也不得据此断言「远端仍是 PREPARING」。
   - **Q2~Q6 逐项的例外凭据格式**（`decisions.md`，每项一条，**不得合并**）：

     ```markdown
     ### EXC-TRANSFER-NNN-Qn
     - 授权人：
     - 时间：
     - Transfer：TRANSFER-NNN
     - Q 编号：Qn
     - 接受的具体缺陷：
     - 影响范围：
     ```

     缺任一字段、`Transfer` 或 `Q 编号` 与本记录不符 → **按不通过处理**。凭据必须从本次 Feature 的远端 `decisions.md` 读取，不接受任意调用方文件替代。Task 身份由 Feature 路径、Transfer 的 From、原 Session 的 Current Task 与目标 Task 文件共同绑定；如凭据另含 `Task` 字段，必须与该 Task 精确相等（重复或不一致拒绝）。保留原六字段格式；没有可唯一绑定的 Task 时即使六字段齐全也拒绝。
   - **例外授权的效力边界（必须明确，否则会误导执行者）**：Q2 / Q4 / Q5 / Q6 一旦失败，S1~S10 的候选枚举或内容校验就会失败（message 不匹配 → S3 无候选；Status 非 COMPLETED → S5；Session 非 TRANSFERRED → S6；product-docs 非 `SELF` → S8）。Resume 端表现为 **Q8 失败**，按 C 类处理，**不得授权**。因此 **D-12 路径 B 的实际适用范围是 Q3**（文件集合不精确，但 Commit 内容自洽、可唯一定位）；其余项只能走路径 A（作废重做）。

**写入门槛**：上述身份绑定、Q8 → Q7 → Q2~Q6/允许的 Q3 例外，以及本地 Git / 当前 Owner / Session ID 检查全部通过之前，不创建新 Session、不更新 Task Owner、不写接管记录。验证失败时允许 fetch 更新 tracking ref、在隔离位置生成验证证据，但不得改变产品记录。独立 SELF 定位不是完整 Resume 的替代品。

通过后：获取指定 Feature 分支 → 核对 SHA → 读取最新 Handoff / Task / Issue → 认领（Owner 改写为新 Session ID）→ 继续开发。

> 回到原电脑的规则见 §4 规则 H-07 / H-08（原电脑回归同步、TRANSFERRED 禁止复活）。

**Resume 与正常释放接管（normal-reclaim）的区分**：Resume 仅适用于经 Transfer 移交的 Task（原 Session TRANSFERRED）；原 Session 正常 Close 释放的 Task 走 `task-management.md` 规则 T-15 / `session-lifecycle.md` 规则 S-08 的常规认领，不得走 Resume。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| Transfer 中途 Session 异常退出 | 远端 PREPARING 记录保留；任何电脑按 H-04/H-05 恢复原 Transfer（fetch 远端读取进度，已成功仓库跳过） |
| 代码仓库 Push 成功但 product-docs Push 失败 | Transfer 保持 PREPARING（阶段 B 未完成）；重试仅补 product-docs 推送，不重做代码 Push（H-05 远端 SHA 验证） |
| Handoff 缺 Commit（空值） | Resume 拒绝执行，提示补全快照（§5 校验 5） |
| product-docs 行记录 `PENDING` | 该快照不是 Transfer 完成态；Resume 拒绝，提示定位到 B Commit 后重试 |
| product-docs 行记录 `SELF` 但最近 Transfer 非 COMPLETED | `SELF` 无有效指代对象，Resume 拒绝执行 |
| product-docs 行记录 `SELF` 但无法唯一定位 | Resume 拒绝执行，报告候选情况（H-13 S1~S10：无候选 / 多候选 / 内容不匹配 / 不在目标分支 / Feature ID 不符） |
| 代码仓库行记录 `SELF` / `PENDING` / 短 SHA / `HEAD` | 视为非法值，Resume 拒绝执行 |
| Pre-Commit 校验（P1~P12）不通过 | 不创建 B Commit，报告失败项（H-13） |
| Post-Commit 校验（Q1~Q8）不通过 | 只报告不自动修复；Q7=确认未包含按 H-12 保持 PREPARING；Q7=无法验证报告「状态未知」；Q7=远端历史异常 STOP 交用户裁决（不 Push、不 force push）；Q2~Q6/Q8 失败按 D-12 两条路径处理（Q8 与 Q7 不可授权；Q2/Q4/Q5/Q6 实际只能走路径 A）；用户裁决前 Resume 拒绝（§5 校验 1 / 8） |
| 最近 Transfer 记录已标注 `- 作废: CANCELLED` | 该记录**不是有效交接凭据**：Resume 拒绝（`resume_transfer_cancelled`）、S1~S10 的 S2 STOP（`s2_transfer_cancelled`）；不得当作 PREPARING，也不得据此恢复原 Session。按 H-04/H-14 根据原 Session 与有无已 Push B 分流；只有原 TRANSFERRED 的缺陷 B作废才走 `transfer-cancel-reclaim` |
| Post 条件复验中 Q8 失败（无法唯一定位 / SHA 不等） | STOP，**不得**用 `decisions.md` 放行；只能按 D-12 路径 A 作废重做（H-14） |
| Post 审计记录缺失 | 不改变 Transfer 已生效的事实；Resume 由 §5 校验 8 独立复验，不依赖审计记录 |
| 接管后原电脑误写 | 靠 Task Owner 校验拦截；冲突记录到 `issues.md`，用户裁决 |

---

## 7. 与其他规范的关系

- Session 状态与 Start/Close 流程 → `session-lifecycle.md`
- Task Owner 与认领 → `task-management.md`
- WIP Commit、Push、禁止 force push → `git-workflow.md`
- Workspace 同步（原电脑回归）→ `workspace-management.md`

---

## 8. 示例

完整示例见 `templates/handoff.md`（含 PREPARING 中断恢复的 Transfer 记录示例）。核心形态（Transfer 完成态；Checkpoint / Close 快照的 product-docs 行写 `PENDING`）：

```markdown
## Git Snapshot
| Repository | Branch | Commit | Push Status |
|---|---|---|---|
| product-docs | feature/FEATURE-001-login | SELF | pushed |
| backend-user | feature/FEATURE-001-login | def5678…（完整 40 位） | pushed |

## Working Tree
All repositories: clean

## Transfer: TRANSFER-001
- From: SESSION-20261118-001
- To: pending
- Status: COMPLETED
```
