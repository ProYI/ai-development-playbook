---
name: session-resume
description: 在新 Session 或新电脑上恢复已完成 Transfer 的工作——定位 Transfer 记录、确认 Transfer COMPLETED 且原 Session TRANSFERRED、核对 Task Owner 与接管权限、检查本地 Git、获取 Feature 分支、逐仓库验证远端包含 Handoff 记录的 Commit SHA、读取最新上下文、创建新 Session 完成接管。Resume 不恢复旧 Session 写权限，而是由新 Session 接管。工具无关。
---

# Skill: session-resume

## 1. 触发条件

**使用本 Skill 当**：
- 在新电脑上恢复一个已 Transfer 的工作。
- 用户指示接手一个 TRANSFERRED 的 Task。
- `session-start` 判定原 Session 为 TRANSFERRED 时转交本 Skill。

**不使用本 Skill 当**：
- 原 Session 是 CLOSED（正常 Close 释放）→ 用 `session-start` 的 normal-reclaim。
- Transfer 仍处于 PREPARING → **不得 Resume**（拒绝接管，规则 H-05）。
- **最近 Transfer 记录已标注 `- 作废: CANCELLED`** → **不得 Resume**；走 `session-start` 的 `transfer-cancel-reclaim`（H-14 / T-16）。
- 尚未发生 Transfer，只是新认领 → 用 `session-start` 新认领。

**是否需要用户发起**：是。接管由用户指示。

**前置状态**：远端 product-docs 存在 Transfer 记录；原 Session 状态 TRANSFERRED。

## 2. 输入与上下文

**必须读取**：
- 远端 product-docs 的 `handoff.md`（Transfer 记录 + §1 快照 + Git Snapshot）。
- 目标 Task 文件（Owner、状态）。
- 原 Session 记录（确认 TRANSFERRED）。
- `standards/handoff.md` §5（Resume 校验清单）、规则 H-07/H-08、**规则 H-13（SELF 定义与 S1~S10 定位流程）**；`standards/session-lifecycle.md` 规则 S-03。
- `templates/session.md`。

**按需读取**：
- `requirement.md` / `design.md` / `contracts/`（恢复工作上下文）。
- `issues.md` / `decisions.md`。

**需要检查的 Git 状态**（每个相关仓库）：
- 本地工作区是否干净。
- 远端是否包含 Handoff Git Snapshot 记录的 Commit SHA。
- 分支名是否与 Handoff 记录一致。

**不需要**：读取完整 Git 历史；扫描无关仓库。

## 3. 执行步骤

1. **定位 Transfer 记录**：fetch 远端 product-docs，读取 `handoff.md` 中最近 Transfer 记录。
2. **确认 Transfer 状态 = COMPLETED，且未作废**：PREPARING → **拒绝接管**，报告原因（规则 H-05）。记录含 `- 作废: CANCELLED` → **拒绝接管**（`resume_transfer_cancelled`）：该记录不是有效交接凭据，恢复按H-04真实状态分流，原TRANSFERRED的已Push B作废才走 `transfer-cancel-reclaim`（H-14 / T-16），**不得**把它当作 PREPARING 或「未推送」。缺 Transfer 记录 → 拒绝。
3. **核对原 Session = TRANSFERRED**：读取原 Session 记录确认状态。若原 Session 非 TRANSFERRED（ACTIVE/PAUSED/CLOSED/不存在）→ 停止，按 `session-start` 决策树处理或请求用户确认。
4. **身份绑定与 Task Owner/接管权限**：从实际 Feature 路径、最近 Transfer ID/From、原 Session Current Task 和目标 Task 文件核对用户指定 Task；任一缺失、重复或不一致即停止。例外凭据只能读取该 Feature 的远端 `decisions.md`；含 Task 字段时必须与当前 Task 一致。Task 状态非 DONE/CANCELLED；Owner 为 `pending-transfer` 或符合移交预期；无其他 ACTIVE Session 冲突 Owner。
5. **Git 只读验证与待执行恢复计划**（逐相关仓库，按 H-11 SHA 语义；允许 fetch，不执行 checkout/merge 或文档写入）：
   1. **fetch 必须更新后续校验实际使用的远端引用**：先检查仓库远端配置（不假设远端名一定是 `origin`）；使用明确 refspec fetch 以更新 Remote Tracking Branch，例如 `git fetch <remote> +refs/heads/<branch>:refs/remotes/<remote>/<branch>`（`+` 仅用于 fetch 更新本地 tracking ref，**不代表允许 Push 强制覆盖远端**）；后续核对必须使用本次 fetch 后的 `<remote>/<branch>`，不得用旧 tracking ref。
   2. 检查本地目标分支是否存在。
   3. **解析 Handoff 记录的 Commit 值**（规则 H-13 / handoff §5 校验 5 分流，**逐仓库判定**）：
      - **空值** → 拒绝执行（Handoff 不完整）。
      - **product-docs 行 = `SELF`** → 仅当最近 Transfer 记录为 COMPLETED 时有效；执行下方 **S1~S10** 定位，得到承载本次 Transfer COMPLETED 的 product-docs Commit 完整 40 位 SHA。若最近 Transfer 非 COMPLETED，`SELF` 无效，拒绝执行。
      - **product-docs 行 = `PENDING`** → 该快照不是 Transfer 完成态（A1 PREPARING / Checkpoint / Close）。**拒绝执行**，提示「请定位到 B Commit 的快照后再 Resume」。
      - **product-docs 行 = 其他任何值**（短 SHA / `HEAD` / 分支名 / 占位符）→ **非法值，拒绝执行**。
      - **代码仓库行 = `SELF` / `PENDING`** → **非法值，拒绝执行**（两者仅对 product-docs 行有效）。
      - **代码仓库行 = 其他值** → 必须是**完整 40 位十六进制 SHA**；短 SHA 视为不完整，拒绝执行。
      - **禁止回退**：不得用本地 HEAD、远端 HEAD、「最近一次提交」、「最后修改 handoff.md 的提交」替代记录值。
   4. 核对三者：**解析出的记录 Commit**、**远端实际 SHA**（本次 fetch 后的 `<remote>/<branch>` HEAD）、**本地 HEAD**。
   5. **本地分支不存在** → 只记录以下待执行动作，步骤 7 全部通过前不得执行： 基于已确认的远端分支创建 tracking branch（`git checkout -b <branch> <remote>/<branch>` 或 `git switch <branch>` 自动跟踪）。
   6. **本地落后于远端且远端包含目标 SHA** → 只记录待执行动作，步骤 7 全部通过前不得执行：仅允许安全 Fast-forward（`git merge --ff-only`）。
   7. **本地超前 / 分叉 / 存在独有提交 / 状态不明** → **停止**，报告差异，不覆盖、不 reset --hard（规则 H-06）。
   8. **恢复计划核对**（实际恢复后在步骤 8 再核对）：本地 HEAD == 目标 SHA（或其后续）、工作区干净、分支名与 Handoff 记录一致。
6. **验证远端包含记录 Commit**：
   - **代码仓库行**：`git branch -r --contains <SHA>` 或等价，确认远端目标分支包含该 SHA；不含 → 停止，报告缺失。
   - **product-docs 行（`SELF`）**：S7 的 `git merge-base --is-ancestor <候选SHA> <remote>/<branch>` 已覆盖；若该步失败即停止。
   - **引用异常**：本次 fetch 后出现「目标分支不存在 / tracking ref 未被更新 / 无共同祖先 / 历史分叉」（Q7 四态中的 `history_anomaly`）或远端不可达（`unknown`）→ 停止接管并报告；**不得**把 `unknown` 当作「远端仍是 PREPARING」，也**不得**用本地 HEAD 顶替记录值。
7. **Post 条件独立复验（强制，不信任审计记录；顺序固定 Q8 → Q7 → Q2~Q6）**：对定位出的 B Commit 重新计算，任一不通过即停止接管：
   - **Q8（定位完整性，不可授权）**：审计块存在时，S1~S10 返回的 SHA 必须等于审计记录登记的完整 `B Commit SHA`；为空、非法、重复或不一致均停止。审计块整块缺失时允许以独立唯一定位的 B SHA 为准，但仍须实际执行 S1~S10、Q7、Q2~Q6 和当前身份/Owner 校验，不接受审计里的 PASS 代替检查。定位失败 → `q8_not_located`；两者不等 → `q8_sha_mismatch`。**不得因为 `decisions.md` 有授权就放行**；本项失败只能走 D-12 路径 A（作废重做）。
   - **Q7（远端状态，不可授权）**：必须为 `contained`。`unknown`（`q7_unknown_not_authorizable`）/ `history_anomaly`（`q7_history_anomaly_stop`）/ `not_contained`（只重试推送）一律停止；**授权不能改变远端事实**。
   - **Q2 / Q3 / Q4 / Q5 / Q6（内容完整性，可逐项授权）**：Q2 message、Q3 文件集合（恰好等于 `handoff.md` + 该 Task + 该 Session，无多余缺失、无 `D`/`R`）、Q4 Transfer Status/From、Q5 Session/Owner、Q6 product-docs=`SELF`。
   - **例外凭据（逐项，不得合并）**：`decisions.md` 中 `### EXC-TRANSFER-NNN-Qn` 块，含授权人、时间、Transfer、Q 编号、接受的具体缺陷、影响范围；缺任一字段或 ID 不符 → 按不通过处理。
   - **例外的作用域边界**：Q2 / Q4 / Q5 / Q6 一旦失败，S1~S10 本就无法定位该 B（候选枚举 / S5 / S6 / S8 失败），最终表现为 **Q8 失败 → 不可授权**。因此**实际可授权的只有 Q3**；其余项只能作废重做。
   - **审计记录不能代替复验**：即使 handoff 中的 Post-Commit 审计记录写着「全部通过」，也必须重算；**不得把审计记录里的 PASS 当作验证结果**。
8. **通过全部前置后恢复 Git 现场并读取最新上下文**：执行步骤 5 已验证的 checkout/fast-forward 计划（只允许安全操作），再次确认本地干净、分支/SHA 正确，以及远端 Task Owner/原 Session 未发生变化；恢复失败或事实变化则停止，仍不创建 Session、不改 Owner。Handoff §1 快照、Task、design、contracts、issues、decisions。
9. **唯一候选写入入口（此前不得写接管记录）**：仅当步骤1~8全部满足，且具体认领文档Commit/Push已授权，按session-start §3c/T-17完成机械preflight、产品级ID查重，再在隔离副本准备新Session/Owner候选（来源resume + 原Session + Transfer ID，ACTIVE格式但无执行权限）。保留本步骤之前全部SELF/Q/Post/授权校验；不复活旧Session、不复用旧B作认领C。普通Push和独立fresh回读真实新C/当前Owner/Session/执行环境及全部专属前置仍通过后，才允许task-execution。拒绝/UNKNOWN保留候选并STOP，不重放或跳过Q7/Q8。
10. **输出恢复结果**：Transfer ID、SELF 定位结果（候选数 / 命中 SHA）、**Post 复验 Q2~Q6 逐项结果**、各仓库 SHA 核对结果、Task Owner 变更、未解决问题、下一步。

### SELF 定位（S1 ~ S10，规则 H-13）

`SELF` 必须可复现地唯一定位，**禁止任何近似替代**（HEAD、最近一次提交、最后修改 `handoff.md` 的提交、时间最接近的提交）。

1. **S1** 确认远端配置与目标分支（不假设远端名一定是 `origin`），用明确 refspec fetch，更新本次比较实际使用的 `<remote>/<branch>`；**从 `features/[<group>/...]FEATURE-NNN-<slug>/handoff.md` 路径推导 `FEATURE_DIR` 与 `FEATURE_ID`**。
2. **S2** 读取最近 Transfer 记录的 Transfer ID、`From`；**同时核对 `FEATURE_ID` 与 Handoff 所在目录一致**。Branch 分三条互不替代的校验：① product-docs 行的 Branch 必须等于 S1 实际 fetch 的目标分支；② 每个代码仓库行的 Branch 必须等于**该仓库自己**的 A1 Branch（逐字符）；③ **不得**拿 product-docs 目标分支与代码仓库 A1 Branch 比较，也不得跨代码仓库借用 Branch。两类失败分别报告 `s2_product_docs_branch_mismatch` / `s2_repo_branch_mismatch`。任一不一致 → STOP。
3. **S3** 用 `FEATURE_ID` + `TRANSFER_ID` 构造期望 message，**精确相等**枚举候选（`--grep` 只能粗筛；**不得硬编码具体 ID**）：

   ```bash
   FEATURE_ID="<从 handoff 路径推导>"
   TRANSFER_ID="<从最近 Transfer 记录读取>"
   EXPECTED_MESSAGE="docs(${FEATURE_ID}): transfer ${TRANSFER_ID} completed"
   git log <remote>/<branch> --format='%H%x09%s' \
     | awk -F'\t' -v m="$EXPECTED_MESSAGE" '$2 == m { print $1 }'
   ```

   Feature ID 不符时候选数为 0 → STOP，**不得放宽匹配**。

4. **S4** 候选数**必须恰好为 1**。0 个 → STOP（无法定位）；≥2 个 → STOP（列出候选交用户裁决）。**不得取最新一个**。
5. **S5** 读该 Commit 的 `<FEATURE_DIR>/handoff.md`（**路径用本次推导并确认唯一的 `<FEATURE_DIR>`，不沿用候选里的其他 Feature 路径**；文件不存在 → STOP）：Transfer ID 一致、Status = COMPLETED、`From` = 原 Session ID。
6. **S6** 同 Commit 中原 Session = TRANSFERRED、Task Owner = `pending-transfer` 或符合移交预期。
7. **S7** `git merge-base --is-ancestor <候选SHA> <remote>/<branch>` 成功。
8. **S8** 该 Commit 中 product-docs 行 = `SELF`、代码仓库行为完整 40 位 SHA（记录自洽）。
9. **S9** 解析结果 = 该候选完整 40 位 SHA。
10. **S10** 任一步失败 → STOP，按类别报告（无候选 / 多候选 / 内容不匹配 / 不在目标分支 / 记录不自洽）。**不得回退 HEAD**。

### 已 Push 旧 B 的重验

对旧 B 完整重跑真实 Post/Resume 检查，不把当前 Index 当作旧 B 的 Pre；历史 message/精确 diff-tree/内容可以重算，历史 Pre 是否执行只能按已有证据记录 UNKNOWN/NOT RUN。仅允许现行 Q3 例外保留 FAIL + 授权，不修改旧 B、不补写其 Pre PASS、不用同 ID 新 B 替换。新 Transfer 的 Pre/Post 仍完整执行。R2 的作废/放弃状态转换本轮未修改。

## 4. 输出要求

**落盘**：
- `sessions/SESSION-新ID.md`（新建，状态 ACTIVE，启动检查记录 Resume 校验结果）。
- `tasks/TASK-NNN.md`：Owner 改写为新 Session ID、变更记录（resume 来源）。
- 必要时 `handoff.md`：接管完成后刷新 §1 快照（标注新 Session 已接管）。

**汇报**：Resume 校验逐项结果、Transfer ID、原 Session、新 Session、**SELF 定位结果（候选数 / 命中 SHA）**、各仓库 SHA、未解决问题。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| Transfer=PREPARING | 拒绝接管（规则 H-05） |
| 最近 Transfer 记录含 `- 作废: CANCELLED` | 拒绝接管（`resume_transfer_cancelled`）；该记录不是有效交接凭据，恢复走 `transfer-cancel-reclaim`（H-14 / T-16） |
| Transfer 记录缺失 / Handoff 记录值为空 | 拒绝执行（Handoff 不完整，§5 校验 5） |
| product-docs 行 = `SELF` 但无法唯一定位 | 拒绝执行，按 S10 报告类别（无候选 / 多候选 / 内容不匹配 / 不在目标分支 / Feature ID 不符 / 记录不自洽） |
| product-docs 行 = `PENDING` | 非 Transfer 完成态快照，拒绝执行，提示定位到 B Commit |
| product-docs 行写了具体 SHA / `HEAD` / 占位符 | 非法值，拒绝执行 |
| 代码仓库行 = `SELF` / `PENDING` 或短 SHA | 非法值 / 不完整，拒绝执行 |
| Post 复验 Q2~Q6 任一不通过 | 停止接管；Q3 可在 `decisions.md` 有**逐项**凭据（授权人/时间/Transfer/Q 编号/缺陷/影响范围）时放行，其余项实际不可授权 |
| Post 复验 Q7 非 `contained` | 停止接管：`unknown` 报告「远端状态未知」；`history_anomaly` 交用户裁决；`not_contained` 只重试推送。**任何授权都不能放行** |
| Post 复验 Q8 失败（无法定位 / SHA 不等） | 停止接管（`q8_not_located` / `q8_sha_mismatch`）；**不得用 `decisions.md` 放行**，只能按 D-12 路径 A 作废重做 |
| 原 Session 非 TRANSFERRED | 停止，转 session-start 决策或请求用户 |
| 本地工作区不干净 | 停止，不 reset --hard（规则 H-05） |
| 远端不含记录 SHA | 停止，报告缺失 |
| 远端不可达（Q7 `unknown`） | 停止接管，报告「远端状态未知」；不得据此断言 Transfer 为 PREPARING，不得改用本地 HEAD 顶替 |
| 远端历史异常（Q7 `history_anomaly`：引用缺失 / 未被 fetch 更新 / 无共同祖先 / 分叉） | 停止接管，报告远端引用 SHA 与 `merge-base` 结果；不自动 merge / rebase / reset，不 force push |
| 分支分叉 | 停止，不覆盖（规则 H-06） |
| Owner 冲突（另一 ACTIVE Session） | 停止，请求用户裁决 |
| Task 已 DONE/CANCELLED | 停止，不接管 |

## 6. 完成条件

全部满足：
1. Transfer=COMPLETED 已确认。
2. 原 Session=TRANSFERRED 已确认。
3. 各仓库记录 Commit 已解析（product-docs 行经 S1~S10 唯一定位）、远端包含、分支一致、本地干净或已 fast-forward。
3a. **Post 条件已独立复验（Q8 → Q7 → Q2~Q6）；例外仅限于 Q3 且凭据逐项完整**（Q7 / Q8 永不放行）。
4. Task Owner 已改写为新 Session ID。
5. 新 Session 记录落盘，状态 ACTIVE。
6. 最新上下文已读取，未解决问题已汇报。
7. T-17新认领C已被权威branch确认，独立复验当前Owner/Session/执行环境；未确认不允许代码写入。认领C与Transfer SELF的B是不同对象，均须独立核验。

**Resume ≠ 恢复原 Session 写权限**：是新 Session 接管（规则 S-03/H-08）。

## 7. 禁止行为

- 不得 Resume 一个仍处于 PREPARING 的 Transfer（规则 H-05）。
- 不得绕过 Transfer COMPLETED。
- 不得自动 `reset --hard` 或丢弃本地修改（规则 H-05）。
- 不得擅自覆盖分叉分支（规则 H-06）。
- 不得恢复已 TRANSFERRED 旧 Session 的写入权限（规则 S-03/H-08）。
- 不得用 normal-reclaim 替代 Resume 接管 TRANSFERRED 的 Task。
- **不得用 HEAD、最近一次提交或「最后修改 handoff.md 的提交」替代 `SELF`**（规则 H-13 S10）。
- **不得在 SELF 定位出现 0 个或多个候选时取最新一个凑数**（规则 H-13 S4）。
- **不得把代码仓库行的 `SELF` 当作合法值**，也不得接受短 SHA。
- 无法核对 Git Snapshot 时停止，不猜测。
- **不得跳过 Post 条件复验**（Q8 / Q7 / Q2~Q6），也不得用 Handoff 里的审计记录代替复验。
- **不得用 `decisions.md` 放行 Q7（非 `contained`）或 Q8（定位失败 / SHA 不等）**。
- **不得把 `PENDING` 当作有效交接凭据**。
- **不得 Resume 一个已作废（`- 作废: CANCELLED`）的 Transfer**；按H-04的真实状态/有无已Push B分流；只有原TRANSFERRED的缺陷B作废属于T-16，不得混用。

## 8. 与其他 Skill 的关系

- 对应 `session-transfer` 的接管方（Transfer 写入的 SHA 字段 = 本 Skill 校验读取的字段）。
- 接管完成后转入 `task-execution`。
- 原电脑回归：用 `workspace-sync`（Batch 3）+ 新 Session（不复活旧 Session）。

### R2 作废分流边界

已作废原ID一律不是Resume凭据，即使原Status仍PREPARING/COMPLETED。已Push B+原TRANSFERRED按H-14/T-16；原本人合法CLOSED按T-15在完整原现场认领；无B PREPARING放弃保持原合法ACTIVE/Owner。新ID/Supersedes不授予权限；只有新B独立Q8/Q7/Post和当前所有权全部通过才可Resume。原会话失联、未知身份/版本、外来Owner不自动处理。
