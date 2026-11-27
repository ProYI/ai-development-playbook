---
name: session-transfer
description: 将当前 Session 的未完成工作安全移交到其他电脑或其他 Session——严格实现 A1/A2/B 两阶段协议：A1 在 product-docs 建立 PREPARING 记录（含各仓库 Base SHA 基线）并 Push 远端；A2 逐代码仓库 WIP Commit + Push + 远端 SHA 验证 + 即时持久化进度；B 全部成功后更新 Owner/Session/Handoff/Snapshot/COMPLETED 并最终 Push product-docs，仅成功后原 Session 置 TRANSFERRED。任何失败保留 PREPARING，可从远端恢复。工具无关。
---

# Skill: session-transfer

## 1. 触发条件

**使用本 Skill 当**：
- 用户要求跨电脑移交未完成工作。
- 当前 Session 需要把现场交给另一个 Session / 另一台电脑继续。
- 当前电脑即将不可用，需要把工作安全持久化到远端以便他机接管。

**不使用本 Skill 当**：
- 只是在本机正常结束 → 用 `session-close`（Close 不做跨电脑持久化）。
- 只是想保存阶段进度 → 用 `session-checkpoint`。
- 接管一个已 COMPLETED 的 Transfer → 用 `session-resume`。

**是否需要用户发起**：是。Transfer 由用户决定发起。

**前置状态**：本 Session 状态 ACTIVE，已认领 Task（Owner=本 Session）。

## 2. 输入与上下文

**必须读取**：
- 本 Session 记录、当前 Task 文件。
- `standards/handoff.md` §4（A1/A2/B 协议）、规则 H-03/H-04/H-05/H-06/H-09/H-10/H-11/H-12/**H-13（Pre-Commit P1~P12 / Post-Commit Q1~Q8 / SELF 定位 S1~S10）**；`standards/session-lifecycle.md` 规则 S-03；`standards/git-workflow.md` 规则 G-08/G-13（WIP 归属）。
- `templates/handoff.md`（Transfer 记录结构）。
- 各相关代码仓库与 product-docs 的 Git 现场。

**需要检查的 Git 状态**（每个相关仓库）：
- 当前分支、工作区变更。
- 远端基线 SHA（明确 refspec fetch 或 `git ls-remote` 获取真实远端 SHA，规则 H-11，**不得用过期 `@{u}`**；与 Resume 的 fetch 方式一致）。
- 远端是否可达。

**不需要**：读取完整 Git 历史；扫描无关仓库。

## 3. 执行步骤（A1 / A2 / B）

### A1：建立 PREPARING 记录（先持久化，含基线）

1. **检查 Session 与 Task 状态**：确认 Session=ACTIVE、Task=IN_PROGRESS、Owner=本 Session。不满足停止。
2. **停止本次代码修改**。
3. **分配 Transfer ID**：`TRANSFER-NNN`（Feature 内递增）。**若远端已存在 PREPARING 记录（恢复场景），严禁新建 ID，继续原 Transfer（规则 H-04）。**
4. **采集每仓库基线**（规则 H-11）：对每个相关代码仓库——
   - **检查远端配置与可达性**：先检查仓库实际 remote 配置（**不假设远端名一定是 `origin`**），确认目标远端分支存在，检查远端可达（`git ls-remote <remote>` 返回有效结果）。
   - **用明确 refspec fetch 更新 Remote Tracking Branch**：`git fetch <remote> +refs/heads/<branch>:refs/remotes/<remote>/<branch>`（与 session-resume 的 fetch 方式一致；`+` 仅用于更新本地 Remote Tracking Branch，**不代表允许 Push 强制覆盖远端**，G-05/H-06 不变），后续比较一律使用本次 fetch 更新后的 `<remote>/<branch>`；或用 `git ls-remote <remote> <branch>` 获取**真实远端 SHA**——此时必须直接使用其返回的 SHA，**不得混用旧 Tracking Branch**；**不得用过期的本地 `@{u}`**。fetch 失败、远端分支不存在或 SHA 无法确认→停止，不得进入 A2。
   - **核对本地 HEAD 与远端真实 SHA 关系**（四情况）：
     - **A 本地==远端** → 正常基线，可继续。
     - **B 本地领先远端** → 识别全部领先提交（数量 / 每个 Commit SHA / Message / Diff / 与当前 Session 当前 Task 的归属关系）。存在用户已有提交、来源不明提交或无法确认归属的提交→**停止并请求用户处理**。所有领先提交都能证明属于当前 Session 当前 Task 也**不得直接 Push**：须向用户列出具体的领先 Commit SHA、数量、Message 和简要内容，取得**对这些具体提交纳入本次 Transfer 并推送的明确授权**（用户对 Transfer 的一般请求不构成自动 Push 授权）；未取得授权不得 Push 这些提交、不得进入会推送这些提交的 A2 操作；取得授权后在 PREPARING 记录中登记 Ahead Commit SHA 列表、每个 Commit 的 Message、授权记录或依据，并注明为本次 Transfer **既有提交**（非 A2 新生成的 WIP Commit）；后续 Push 遵循既有 Transfer 协议，不得 force push。
     - **C 分叉** → 停止（H-06）。
     - **D 远端不明** → 停止。
   - **记录**：Repository、Branch、Base SHA（注明具体获取方式：refspec fetch / ls-remote）、初始工作区状态、初始 Push 状态；情况 B 获授权时另登记 Ahead Commit 清单（按 `templates/handoff.md` 阶段 A1 字段）。基线无法确认**不得进入 A2**。
5. **写 handoff.md Transfer 记录**：Transfer ID、From=本 Session、To=pending、Status=PREPARING、各仓库基线表（按 `templates/handoff.md` 阶段 A1 字段）。
6. **Commit 并 Push product-docs** 到 Feature 分支。**此 Push 失败不得开始任何代码仓库操作**，重试推送 product-docs 即可。

### A2：逐代码仓库保存现场（逐仓库 + 即时持久化）

对每个相关代码仓库**分别**执行（**Branch 一律用该仓库 A1 记录的 Branch**，不另立字段、不改用调用方传入的分支）：

1. **检查工作区变更**。
2. **WIP Commit 归属与暂存安全**（规则 G-13，不允许为完成 Transfer 牺牲安全）：
   - `git status --short` + `git diff` + `git diff --cached`。
   - **未跟踪文件**：逐个检查内容与来源，只暂存确认由本 Session 创建且属于本 Task 的；来源不明不得纳入。
   - **同文件混合修改**：可区分则按 hunk 选择性暂存（`git add -p <file>`）；无法区分则停止该文件暂存请求用户。
   - 只对确认属于本 Session 的内容暂存（`git add <file>` / `git add -p` / `git add <confirmed-new-file>`），**不得 `git add -A`/`git add .`**。
   - 暂存后再次 `git diff --cached` 复核，无混入方可创建 WIP Commit（消息 `wip(TASK-NNN): checkpoint before session transfer`，规则 G-04；无修改则跳过 commit 但仍需记录）。
   - 无法安全生成 WIP Commit → **停止 Transfer**，不猜测、不扩大提交范围。
3. **Push 该代码仓库**到对应 Feature 分支。
4. **验证远端实际 SHA**：`git ls-remote` 或 `git fetch` 后核对目标 SHA 存在于远端分支。
5. **更新该仓库记录**：Push 结果（success/failed/pending）、**目标 Commit SHA**（远端验证后的实际 SHA，**完整 40 位**）。
6. **尽可能立即持久化 product-docs 进度**：Commit 并 Push product-docs（使本仓库进度远端可见），缩小“代码已 Push 但进度未持久化”的故障窗口。

**不得等所有代码仓库完成后才统一记录 A2 结果**——逐仓库推进。

**product-docs 进度 Push 失败时（规则 H-10）**：
- 不得宣称进度已持久化；保留本地记录；代码仓库侧已验证成功的事实不回滚。
- 本电脑仍可用时：继续安全重试 product-docs 进度持久化（不 force push）。
- 本电脑不可用时：新电脑恢复按 §“中断恢复”核实。

### B：完成移交（最终状态原子持久化 + 双段校验，规则 H-12 / H-13）

**前置条件：所有相关代码仓库 Push 全部成功，且进度已持久化到远端 product-docs（以远端实际状态验证，规则 H-05）。**

**核心原则**：Task Owner、Transfer COMPLETED、原 Session TRANSFERRED、Git Snapshot 最终 SHA 必须作为**同一个 product-docs Commit** 提交并 Push；**远端确认包含该 Commit 后最终状态才生效**。不得出现“远端 COMPLETED + 原 Session ACTIVE”的不一致状态。

**B 阶段分两段校验，不得合并**：Pre-Commit 校验暂存区与预期 message（Commit 尚不存在）；Post-Commit 校验真实 Commit 与可定位性。**Pre 未全部通过不得创建 Commit；Post 未全部通过不得宣称 Transfer 完成。**

#### 步骤 0：Pre-Commit Validation（P1 ~ P12，对象 = 暂存区 + 预期 message）

1. **P1** 核对所有相关代码仓库 Push 成功，且 A2 目标 SHA 已按 H-05 用远端实际状态验证。不满足 → 回 A2，不进入 B。
2. **P2** 每个代码仓库行 Commit 列为**完整 40 位十六进制 SHA**（拒绝短 SHA / 分支名 / `HEAD` / `SELF` / `PENDING` / 占位符）；仓库对象格式必须为 `sha1`。
3. **P3** 每个代码仓库行 Commit 列与 A2 记录的该仓库目标 SHA **逐字符一致**（B-08 漂移拦截点）。
4. **P4** 每个代码仓库行 Branch 列与**该仓库 A1 记录的 Branch** 逐字符一致（Branch 唯一权威来源是 A1；A2 操作继承 A1 Branch，A2 记录不单列；不得用本次目标分支代替记录值）。
5. **P5** 每个代码仓库行 Push Status = `pushed`。
6. **P6** product-docs 行 Commit 列 = **字面量 `SELF`**（不得写 HEAD / 短 SHA / 自身 SHA / `PENDING` / 占位符）。
7. **P7** product-docs 行 Branch 列 = 本次 B Commit 将要推送的目标分支。
8. **P8** 预期 message **严格等于** `docs(FEATURE-NNN): transfer TRANSFER-NNN completed`（用本次实际 ID，不改写、不加前后缀）。
9. **P9** `git diff --cached --name-status` 的文件集合**恰好等于**允许集合（`handoff.md` + 该 Task 文件 + 该 Session 文件）：不得多、不得少、不得出现 `D` / `R`。**只检查「三类文件存在」不合格**。
10. **P10** `git ls-files -u` 为空（Index 无未解决的 stage 1/2/3 冲突条目）。
11. **P11** 用 `git show :<path>` 读**暂存区 stage-0 内容**（不是工作区）核对：Transfer 记录 Status = COMPLETED，`From` = 原 Session ID。**读不到 stage-0 即不通过**。工作区已改但忘记 `git add` 时，只看工作区会漏检。
12. **P12** 用 `git show :<path>` 读暂存区 stage-0 内容核对：原 Session Status = TRANSFERRED，Task Owner = `pending-transfer`（或约定接管方）。

任一 P 项不通过 → **不创建 B Commit**，报告失败项与修正建议。

#### 步骤 1 ~ 4：提交、推送、远端确认

1. **本地准备最终变更**（远端权威状态仍为 PREPARING + ACTIVE）：
   - Task Owner → `pending-transfer` 或约定接管方（Task 文件）。
   - Transfer Status → COMPLETED（handoff Transfer 记录）。
   - 原 Session → TRANSFERRED（Session 记录，**本地标记，Push 成功后才远端生效**）。
   - Git Snapshot → 代码仓库行完整 40 位 SHA、product-docs 行 `SELF`；Handoff §1 快照刷新。
   - 写「阶段 B 记录」字段：强制 message 原文、Pre 校验结果、**最终 Commit SHA 写 `SELF`**、**Post 结果写「待审计」**。
   - **不得**在 B Commit 内填写实际 B SHA 或 Q1~Q8 结果——这些值此刻尚不存在（H-13）。
2. **将以上全部变更作为同一个 product-docs Commit**，message **必须**为 `docs(FEATURE-NNN): transfer TRANSFER-NNN completed`（强制格式，SELF 定位依赖它，不得改写）。
3. **Push 该最终 Commit 到 product-docs Feature 分支**。
4. **远端确认**：见步骤 5 的 Q7 四态判定（**不得用「fetch 失败」推断「未 Push」**）。

#### 步骤 5：Post-Commit Validation（Q1 ~ Q8，对象 = 真实 Commit）

1. **Q1 捕获时点**：Commit 创建后**立即**执行 `B_SHA=$(git rev-parse HEAD)` 并单独保存。此后所有校验与审计记录一律用 `B_SHA`，**不得再用 `HEAD`**。
2. **Q2** `git log -1 --format=%s "$B_SHA"` 严格等于强制 message。
3. **Q3** `git diff-tree --no-commit-id --name-status -r "$B_SHA"` 的文件集合**恰好等于**允许集合（handoff + 该 Task + 该 Session），无多余、无缺失、无 `D`/`R`。
4. **Q4** `git show "$B_SHA":<path>` 核对 Transfer Status = COMPLETED、`From` = 原 Session ID。
5. **Q5** `git show "$B_SHA":<path>` 核对原 Session = TRANSFERRED、Task Owner 符合移交预期。
6. **Q6** 该 Commit 中 product-docs 行仍为 `SELF`（**不得回填自身 SHA**）。
7. **Q7 四态**（按顺序机械判定，不得跳步；`<ref>` = 本次 fetch 更新后的 `refs/remotes/<remote>/<branch>`）：
   1. `git ls-remote <remote> refs/heads/<branch>` 非零 → **unknown**（不可达 / 认证失败 / 网络中断）。
   2. `ls-remote` 成功但为空 → **history_anomaly**（目标分支不存在）。
   3. `git fetch <remote> +refs/heads/<branch>:<ref>` 失败 → **unknown**。
   4. `<ref>` 无法解析为 commit，或其 SHA 与 `ls-remote` 返回值不一致 → **history_anomaly**（引用未被本次 fetch 更新）。
   5. `git cat-file -e "$B_SHA^{commit}"` 失败 → **history_anomaly**。
   6. `git merge-base "$B_SHA" <ref>` 失败 → **history_anomaly**（无共同祖先）。
   7. `merge-base --is-ancestor "$B_SHA" <ref>` 成功 → **contained**，通过。
   8. `merge-base --is-ancestor <ref> "$B_SHA"` 成功（远端是 B 的祖先）→ **not_contained**，按 H-12 只重试推送。
   9. 其余（双方各有独有提交）→ **history_anomaly**（历史分叉）。
   - **unknown** → 报告「远端状态未知」，保留本地 Commit，稍后重试；**不得断言 PREPARING，不得宣称完成**。
   - **history_anomaly** → STOP 交用户（H-06）：**不得自动 Push、不得 force push、不得自动 merge / rebase / reset**。
8. **Q8** 按 S1~S10 定位，返回的 SHA **必须等于 `B_SHA`**（不是「能返回一个候选」就算通过）。

**全部通过 → 写 Post-Commit 审计记录（步骤 6）→ 向用户报告 Transfer 成功**（远端权威状态 = COMPLETED + TRANSFERRED，一致）。

#### 步骤 6：写 Post-Commit 审计记录（独立 docs Commit）

1. 在 `handoff.md` 阶段 B 记录下追加「Post-Commit 审计记录」：`B_SHA`、Q1~Q8 逐项结果、验证时间、证据位置。
2. 作为**独立 Commit** 提交并 Push，message `docs(FEATURE-NNN): transfer TRANSFER-NNN post-audit`。
3. **该 Commit 不是 B Commit**，不参与 H-12 原子性；Push 失败只记「审计未持久化」，不重做 B 阶段、不改 B Commit。
4. 审计记录**不能替代验证**：Resume 必须独立重算 Q2~Q6（handoff §5 校验 8）。

#### Post-Commit 失败处理（规则 H-13 / D-12）

- **默认只报告，不自动修复**：不得自行 force push，不得用追加 Commit 去「覆盖」失败结论。
- **Q7 = 确认未包含** → 按 H-12：远端保持 PREPARING + 原 Session ACTIVE；保留本地 Commit；恢复继续原 Transfer ID，**只重试推送该 Commit**，不重建、不 amend、不重做代码仓库 Push。
- **Q7 = 无法验证** → 停止，报告「远端状态未知」；保留本地 Commit；稍后重试 Q7。**不得断言 PREPARING，也不得宣称完成。**
- **Q7 = 远端历史异常** → STOP 交用户（H-06）：报告远端引用 SHA、`B_SHA`、`merge-base` 与 ancestor 结果；**不得自动 Push、不得 force push、不得自动 merge / rebase / reset**，也不得描述为「未包含」或「已推送」。
- **Q2 / Q3 / Q4 / Q5 / Q6 / Q8 失败**：
  - **未 Push** → 丢弃本地 B Commit，修正后重跑完整 Pre（P1~P12）+ Post（Q1~Q8）。
  - **已 Push** → B Commit 已是远端历史，**追加 Commit 改不了它**。二选一：
    - **路径 A（作废重做）**：严格按H-04/H-14的有无已Push B和原Session真实状态分流。原TRANSFERRED不复活，合法释放后T-16；原ACTIVE仅本人合法Close，在完整原现场normal-reclaim；未知/无法合法Close STOP。追加真实B/原因/授权/时间，保留历史状态与旧B，新ID重采A1且预查message无候选；不得以“新消息天然唯一”省略检查。

    - **路径 B（用户逐项例外授权）**：用户在 `decisions.md` 按 `handoff.md` §5 校验 8 的格式**逐项**记录（授权人、时间、Transfer、Q 编号、接受的具体缺陷、影响范围）。**实际只对 Q3 有效**：Q2/Q4/Q5/Q6 失败会让 S1~S10 定位失败（表现为 Q8 失败），**不得授权**；**Q7、Q8 永不适用例外授权**。
  - 新 Transfer / 新 B 必须完整执行 Pre + Post；路径 B 的已 Push 旧 B 则完整重跑其真实 Post/Resume 与历史对象检查，不能用当前 Index 伪造旧 B 的 Pre PASS、amend 旧 B 或生成同 ID 第二个 B。Q3 保留 FAIL + 精确授权，其他项必须通过。此处不改变 R2 恢复转换。
  - **作废的三条硬约束**：Transfer 状态仍只有 2 态（作废是记录注解，不得把 `Status` 改成 `CANCELLED`）；旧 B Commit 与旧记录**保留**；**不得**把作废当成 PREPARING 或「未推送」。
- **不提供 force push 路径**：H-06 不变，D-12 不含 force push 选项。追加 Commit 只能用于「补记审计」这类不改变 B 内容的场景。
- **用户裁决前**，该 Transfer 不得被 Resume 接管（由 Resume §5 校验 8 强制拦截）。

### 中断恢复（PREPARING 状态，本机或他机）

按规则 H-04 / H-05 / H-10：

1. **fetch 并读取远端 product-docs 的 Transfer 记录**，**继续原 Transfer ID**（不新建、不覆盖原记录，追加恢复日志）。
2. **逐仓库核实**（规则 H-10 细则）：
   - 从该仓库 A1 的 **Base SHA** 起检查远端分支新增提交。
   - 结合 **WIP Commit Message**（`wip(TASK-NNN): ...`）、提交内容（diff）、远端实际 SHA 综合判断。
   - **判定成功（可跳过）三条件同时满足**：目标提交属于本次 Transfer（Message 匹配本次 Task + 内容与 Handoff 记录一致）、远端分支包含该目标提交、可由 Base SHA 可达。
   - **A1 情况 B 已登记并授权的领先提交（既有提交，非 A2 WIP Commit）**：依据 PREPARING 记录登记的 SHA / Message / Diff / 授权记录识别，与本次 WIP Commit 区分处理；判定其已成功推送须同时满足远端包含、可由 Base SHA 到达、**SHA 与 PREPARING 登记的授权 SHA 完全一致**（不得仅凭 Message 相似认定）。
   - **必须停止请求用户的情形**：Base SHA 之后有多个无法区分归属的提交 / 无法证明目标提交与本次 Transfer 的关系 / 远端分叉（出现非本次 Transfer 的提交）/ Base SHA 在远端已不存在 / 出现**未登记**的新提交或提交 SHA 与 PREPARING 记录登记不一致。
3. 明确成功的仓库跳过不重做；只补做 failed/pending 的仓库与未完成的 product-docs 推送。
4. **若本地已存在未推送的 B Commit（Post Q7 失败场景）**：直接重试推送该 Commit，**不重建、不改写 message、不 amend**；推送成功后重跑 Q1~Q8。
5. 不得猜测、不得重复覆盖、不得 force push（规则 H-06）。

## 4. 输出要求

**落盘**：
- `handoff.md`：Transfer 记录（A1 基线表 / A2 逐仓库目标 SHA（完整 40 位）+Push 结果+进度持久化 / B COMPLETED + 强制 message + 最终 SHA=`SELF` + Pre（P1~P12）结果 + Post「待审计」）、**Post-Commit 审计记录**（B SHA + Q1~Q8 + 时间 + 证据）、§1 快照（product-docs 行 `SELF`）、恢复日志。
- `tasks/TASK-NNN.md`：Owner 更新（B 阶段，`pending-transfer`）、变更记录。
- `sessions/SESSION-ID.md`：状态 TRANSFERRED（仅 B 最终 Push 成功后）、Transfer ID 关联。
- 代码仓库：WIP Commit + Push（A2）。

**汇报**：Transfer ID、各仓库 Base/目标 SHA、Push 结果、进度持久化状态、Transfer 状态（PREPARING/COMPLETED）、原 Session 状态、B Commit SHA、Post 结果（含 Q7 四态结论与远端引用 SHA）、审计记录是否已持久化、未完成步骤与恢复入口。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| A1 product-docs Push 失败 | 不开始代码操作；重试推送 product-docs（规则 H-09） |
| 某代码仓库 Push 失败 | Transfer 保持 PREPARING；记录 failed；其他仓库不回滚；重试只补该仓库（规则 H-03） |
| product-docs 进度 Push 失败（A2 中） | 按 H-10：不宣称持久化、保留本地、恢复时核实（不猜测不覆盖） |
| 远端分叉 | 停止，报告双方 HEAD，交用户处理（规则 H-06），不 force push |
| 重复执行同一 Transfer | H-05 幂等：COMPLETED 只确认不重做；PREPARING 按远端 SHA 验证跳过已成功仓库 |
| Session 异常退出 | Transfer 停留 PREPARING；远端可读记录支持他机恢复 |
| 无法证明某仓库状态 | 停止请求用户（H-10），不猜测 |
| Pre-Commit 校验（P1~P12）不通过 | 不创建 B Commit，报告失败项与修正建议（H-13） |
| Post-Commit 校验（Q1~Q8）不通过 | 只报告不自动修复；Q7=确认未包含按 H-12 保持 PREPARING 只重试推送；Q7=无法验证报告「远端状态未知」；Q7=远端历史异常 STOP 交用户（不 Push、不 force push）；Q2~Q6/Q8 失败按 D-12 两条路径（Q3 可逐项授权；Q2/Q4/Q5/Q6 实际只能作废重做；Q7/Q8 不可授权）；用户裁决前不得 Resume（H-13 / D-12） |
| Post 失败且已 Push，用户选择作废 | 追加 `- 作废: CANCELLED（…B Commit SHA…）`，按H-04真实状态合法释放/本人Close，原已TRANSFERRED不复活；**不得**改写历史 `Status`、不得删除旧记录、不得 revert / force push 旧 B。只有原TRANSFERRED走H-14/T-16，其余按H-04分流，再走新ID |
| 审计 Commit Push 失败 | 不重做 B 阶段、不改 B Commit；记「审计未持久化」，Resume 端由独立复验覆盖（H-13） |
| SELF 定位到 0 个或多个候选 | 停止，报告候选情况，不取最新一个凑数（H-13 S4） |

## 6. 完成条件

全部满足：
1. **所有相关代码仓库 Push 成功且远端 SHA 已验证，进度已持久化**。
2. Transfer 记录完整（A1 基线 + A2 逐仓库目标 SHA（完整 40 位）+ 进度持久化 + B 阶段 Pre 结果 + Post 审计记录）。
3. **最终状态（Owner=pending-transfer、Transfer=COMPLETED、原 Session=TRANSFERRED、Git Snapshot 最终 SHA）作为同一 product-docs Commit 已 Push 且远端确认包含**（规则 H-12）。
4. **Pre-Commit（P1~P12）与 Post-Commit（Q1~Q8）全部通过**，且 B Commit 可被 S1~S10 唯一定位（规则 H-13）。
5. 原 Session 远端权威状态 = TRANSFERRED。
6. Handoff §1 快照与 Git 现场一致（product-docs 行 = `SELF`，代码仓库行 = 完整 40 位 SHA）。

任一未满足 → Transfer 保持 PREPARING（远端权威），原 Session 保持 ACTIVE（远端权威），不算完成。

## 7. 禁止行为

- 不得简化为一次普通 Git Push（必须 A1/A2/B 全流程）。
- 不得在代码仓库未全部成功时进入 B 阶段。
- 不得在 product-docs 最终 Push 失败时将原 Session 标 TRANSFERRED（远端权威仍 ACTIVE，规则 H-12）。
- 不得出现远端 COMPLETED + 原 Session ACTIVE 的不一致状态（COMPLETED 与 TRANSFERRED 必须同 Commit）。
- 不得新建 Transfer ID 恢复中断（规则 H-04）。
- 不得覆盖远端来恢复（规则 H-06），不 force push。
- 不得按普通 Close 置空 Owner（Transfer 的 Owner 更新为 `pending-transfer`）。
- 不得伪装 PREPARING 为 COMPLETED。
- 不得猜测无法核实的仓库状态（规则 H-10）。
- **不得在 Pre-Commit（P1~P12）未全部通过时创建 B Commit**（规则 H-13）。
- **不得把 Post-Commit（Q1~Q8）失败当作「稍后再说」**：失败必须报告，且该 Transfer 在用户裁决前不得被 Resume 接管。
- **不得 force push**（H-06 禁止，无例外；D-12 不提供该选项），也不得用追加 Commit 掩盖 Post 失败；用户例外授权须记 `decisions.md`（D-12），且只对 Q3 有实际作用域。
- **不得把作废写成第三个 Transfer 状态**：作废只能以 `- 作废: CANCELLED（…）` 注解追加；`Status` 仍是 `PREPARING` / `COMPLETED`。不得删除、改写或覆盖旧 Transfer 记录，不得 revert / 删除已 Push 的旧 B Commit。
- **不得在作废后复用旧 Transfer ID 或旧 B Commit 的字段**：新 Transfer 必须新 ID，并从 A1 重新采集与验证（H-14）。
- **不得把作废的 Transfer 描述成「PREPARING」「未推送」或「可 Resume」**：作废记录不是有效交接凭据（H-14 第 3 条）。
- **不得在 B Commit 内填写实际 B SHA 或 Q1~Q8 结果**（此刻不存在，违反 H-13）；B Commit 内只能写 `SELF` 与「待审计」。
- **不得改写 B Commit message**（SELF 定位依赖强制格式 `docs(FEATURE-NNN): transfer TRANSFER-NNN completed`）。
- **不得把 product-docs 行写成 HEAD / 短 SHA / 自身 SHA / 占位符**；Transfer 完成态只能写 `SELF`，其他快照只能写 `PENDING`。也不得把代码仓库行写成 `SELF` / `PENDING`。
- **不得在 SELF 定位出现 0 个或多个候选时取最新一个凑数**（规则 H-13 S4）。
- 不自动 Merge 主分支、不 reset --hard、不丢弃本地修改（规则 G-05）。

## 8. 与其他 Skill 的关系

- 前置：`session-start` / `task-execution`；Transfer 前建议先 `session-checkpoint`。
- 接管方用 `session-resume`（仅有效 COMPLETED 才放行；已作废的 Transfer 不放行）。
- Transfer被作废后：不是session-resume；H-04按原状态分流，仅原TRANSFERRED的缺陷B作废走session-start的T-16，真实Close走T-15，无B放弃保持原合法Owner。
- 原电脑回归用 `workspace-sync`（Batch 3 脚本）+ 新 Session。

### R2 恢复/放弃入口（H-04/H-14，先核实再写入）

1. fresh fetch，绑定Feature/Task/原Transfer/原Session，核对Owner、全部本地/远端Git事实；取得用户对原写者停止开发写入的持久化确认。未知/竞争/外来Owner STOP，不能拿授权替代SHA证据。
2. **未作废PREPARING继续**：继续原ID，H-10核实部分Push，成功者跳过；本地已有B按H-12只补该B的Push，未知STOP。协议操作者不是新的编码Owner。
3. **无B PREPARING放弃**：用户在decisions明确批准；再次确认原本地与远端无B，追加作废、无B事实、A1/A2/Push盘点，保留PREPARING与原合法ACTIVE/Owner，Snapshot PENDING。原会话可继续，或本人正常Close后normal-reclaim；不填虚构B SHA/SELF、不回滚已Push代码。
4. **已Push缺陷B作废**：从真实B/A1内容独立绑定并验证远端包含，不修改B。原TRANSFERRED合法释放后T-16；原ACTIVE仅本人真实Close、完整原现场T-15；PAUSED/BLOCKED须S-05才可先恢复；会话失联STOP，不代Close。Q4错误Status历史不重写。
5. 新ID/Supersedes重采A1，预先精确检查新message/ID无占用；只有新B可作新SELF。作废原ID不可继续。
6. 所有文档修改区分本地、Commit、Push与远端可见；Commit/Push须任务具体授权，不自动执行。重复时先确认同一授权/Owner/状态，已完成只确认、未持久化补同一操作、冲突STOP。
