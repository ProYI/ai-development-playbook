# Session Lifecycle — Session 生命周期规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §6
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义 AI 编码会话（Session）的状态、生命周期操作（Start / Checkpoint / Close / Transfer / Resume），使 Session 可以安全启动、暂停、移交和关闭，并与 Task 生命周期解耦。

**适用范围**：所有在产品 Workspace 中执行研发工作的 AI Session（Claude Code、Codex 或其他工具）。本规范工具无关，不依赖任何 AI 工具的专有 Session 机制。

**边界**：Session 不属于任务层级（Feature → Task → Subtask）；Task 状态见 `task-management.md`。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Session | 一次 AI 编码工具的连续工作会话，是执行载体 |
| Session ID | 格式 `SESSION-YYYYMMDD-NNN`（NNN 为同一日内三位序号） |
| Session 记录 | 文件 `features/[<group>/...]FEATURE-NNN-<slug>/sessions/SESSION-YYYYMMDD-NNN.md`，每个 Session 独占一份 |
| Owner | Session 认领的 Task（见 `task-management.md` 规则 T-08） |

**规则 S-01（ID 唯一性）**：创建 Session 前必须检查产品内所有Feature的 `sessions/` 索引及基本身份记录，保证同一产品内 ID 唯一；不得仅依赖时间戳保证唯一。

**规则 S-02**：每个 Session 独占自己的记录文件，不得修改其他 Session 的记录。

---

## 3. Session 状态机

状态集合（唯一权威定义，其他文档引用本表）：

| 状态 | 含义 |
|---|---|
| ACTIVE | 正在执行 |
| PAUSED | 主动暂停（计划内暂停，预期恢复） |
| BLOCKED | 执行受阻（依赖、环境或决策缺失） |
| TRANSFERRED | 工作现场已移交其他 Session 或其他电脑 |
| CLOSED | 正常结束 |

合法状态转换：

| 从 | 到 | 触发条件 |
|---|---|---|
| ACTIVE | PAUSED | 用户或 Session 主动暂停，记录暂停原因与恢复入口 |
| ACTIVE | BLOCKED | 遇到阻塞，记录原因 |
| ACTIVE | TRANSFERRED | Transfer 协议进入 COMPLETED（见 `handoff.md`） |
| ACTIVE | CLOSED | Close 流程完成（见 §5.3） |
| PAUSED | ACTIVE | 恢复（同电脑同一 Session 继续，验证上下文后执行） |
| BLOCKED | ACTIVE | 阻塞解除 |

**非法转换处理规则**：

- **规则 S-03**：TRANSFERRED 不能自动恢复 ACTIVE。已移交的旧 Session 不得恢复写入权限；如需恢复，必须创建新 Session 并按 `handoff.md` 的 Resume 流程重新认领，或由用户执行明确的重新指派流程。
- **规则 S-04**：CLOSED 不能自动恢复 ACTIVE。如需继续相关工作，创建新 Session 走 session-start 认领。
- **规则 S-05**：PAUSED/BLOCKED 恢复 ACTIVE 时必须先验证：Task 状态未变为 DONE/CANCELLED、Owner 仍是本 Session、Git 现场与暂停记录一致。任一失败则停止并报告。

---

## 4. Session Start

所有入口遵循task-management **T-17**；本节只定义启动顺序，不重复维护认领协议。

1. 读取规范、Feature requirement/design、Task及最近Handoff/Transfer；判定new/normal-reclaim/Resume/transfer-cancel-reclaim。
2. 只读检查唯一权威remote/branch、fresh版本、完整Git现场、依赖与Owner。normal-reclaim先满足§5.3.3，Resume保留全部H-13/Post/授权，作废恢复保留H-04/H-14/T-16。
3. 产品级ID查重，确定不同执行者的执行环境；确认具体认领文档Commit/Push授权。此时**不创建Session记录、不改Owner**。
4. 全部前置通过后，按T-17在获准隔离副本准备新Session/Owner候选及真实C；本地ACTIVE格式不是开工许可。
5. 普通Push竞争并独立fresh回读最新Task/Session/C；完整确认后才开始执行。

异常：preflight失败保持原记录与用户修改，不为一次失败启动创建BLOCKED Session；候选已生成而Push失败/未知时保留候选、停止开工，按T-17只读复验。已经合法工作的Session受阻仍按既有ACTIVE→BLOCKED处理，不能混淆。

---

## 5. 生命周期操作

### 5.1 Checkpoint（阶段进度记录）

开发过程中的重要节点必须写检查点到 Session 记录：当前进度、已完成、未完成、问题、发现、风险、下一步计划。Checkpoint 不改变 Session 状态（仍为 ACTIVE）。

**规则 S-06**：Transfer 前、接近上下文上限前、完成一个 Subtask 后必须 Checkpoint。

### 5.2 Pause / Block

- Pause：记录暂停原因 + 恢复入口（当前分支、未完成事项），状态 PAUSED。
- Block：记录阻塞原因、需要的决策或依赖，状态 BLOCKED；影响 Task 时同步更新 Task 状态（`task-management.md`）。

### 5.3 Close（正常结束）

1. 检查 Git 分支、工作区、变更文件（如实记录，不擅自清理）。
2. 更新 Task 与 Subtask 状态；**未完成的 Task 释放 Owner**（Owner 置空并登记释放记录，Task 保持 IN_PROGRESS / BLOCKED，不改状态——见 `task-management.md` 规则 T-15）。
3. 登记 Issue、Hotfix、重要设计变化（见 `exception.md`）。
4. 更新 Session 记录（含最终检查点）。
5. 更新 Handoff（当前现场快照，见 `handoff.md`）——使下一个 Session 可以在不依赖本 Session 的情况下接管。
6. 检查文档与状态一致性。
7. 状态置 CLOSED。

**规则 S-07**：Close = 正常结束，**不代表任务完成**（Task DONE 由状态机与 Review 决定）。Close 不自动 Commit、Push 或 Merge，不擅自清理未提交修改；未提交内容如实记录在 Handoff 中。

**规则 S-08（Close 后接管与 Transfer Resume 的边界）**：

按原 Session 状态决定接管路径（与 `task-management.md` 规则 T-15.2 表一致）：

- **原 Session CLOSED → normal-reclaim**：先满足§5.3.3的远端关闭事实（仅本地CLOSED不够）；新 Session 已能读取最新 Task/Session/Handoff/Git 现场，走 session-start 常规认领校验（T-15.3），**不需要 Transfer 协议**。
- **原 Session TRANSFERRED，且最近 Transfer 未作废 → 只能 Resume**：必须通过 `handoff.md` §5 全量校验（Transfer COMPLETED、远端包含记录 SHA 等）；**不允许 normal-reclaim**，跨电脑接力不得绕过两阶段协议。
- **原 Session TRANSFERRED，且最近 Transfer 记录已标注 `- 作废: CANCELLED` → 只能 `transfer-cancel-reclaim`**（`task-management.md` 规则 T-16 / `handoff.md` 规则 H-14）：Resume 要求有效 COMPLETED，已作废即不成立；normal-reclaim 要求原 Session CLOSED，也不成立。按规则 S-09 执行。
- **原 Session ACTIVE / PAUSED → 禁止接管**（双写风险）。
- **原 Session 不存在 / 状态无法确认 → 停止，请求用户确认**。

三条接管路径（normal-reclaim / Resume / transfer-cancel-reclaim）不得混用。

**规则 S-09（Transfer 作废后的 Session 侧约束，不新增状态）**：

1. **旧 Session 不复活**：本条只适用于原已 TRANSFERRED 的缺陷 B作废；作废**不改变**原 Session 的 `TRANSFERRED` 状态（规则 S-03 不变）；只允许在原 Session 记录追加「其 Transfer 已作废、不得继续写入」的备注。不得因为作废而把旧 Session 改回 ACTIVE / PAUSED / CLOSED。
2. **新 Session 的产生方式**：仍是**新建** Session（`SESSION-YYYYMMDD-NNN`，S-01 查重），状态 ACTIVE；它**不是**旧 Session 的复活。启动检查必须记录接管路径为 `transfer-cancel-reclaim`、被作废的 Transfer ID 与原 Session ID。
3. **权限来源**：新 Session 的执行权限来自 `decisions.md` 的用户授权 + T-16 的认领登记（Owner 改写为新 Session ID），**不来自**被作废的 Transfer，也不来自旧 Session。
4. **与 Close 接管的区别**：Close 接管（normal-reclaim）的原 Session 是 CLOSED、且 Handoff 现场有效；作废恢复的原 Session 是 TRANSFERRED、且最近 Transfer 记录**无效**。两者不得互相替代，也不得共用一个来源标记。

### 5.3.1 Close的持久化事实分层（S-07 / B-07）

Close的状态仍只有CLOSED，不新增Session/Task/Transfer状态。以下是**观测事实**，不能混为一个“关闭完成”标记：

| 事实 | 必需证据 | 尚无证据时 |
|---|---|---|
| 本地Close | 本地Session=CLOSED、未完成Task Owner释放、最终Checkpoint与Handoff一致 | FAIL/BLOCKED；不得进入持久化或接管 |
| 文档已Commit | 实际完整SHA及其Task/Session/Handoff内容和文件集合 | NOT RUN或明确FAIL；不能用HEAD代猜旧关闭Commit |
| 远端包含关闭Commit | 指定remote/branch显式fetch + 完整SHA祖先关系 + 回读最新状态 | UNKNOWN/FAIL；Push退出0不足以证明 |
| 独立副本可见 | 另一工作副本独立fetch/clone，同SHA可读且最新Task/Session/Handoff一致 | NOT RUN；不能以本地远端引用代替他机读数 |

默认Close只完成本地层，不自动Commit/Push/Merge。报告必须持续列出各层、Git现场和未提交代码；本地CLOSED/Owner空、远端ACTIVE/旧Owner是**尚未持久化的合法中间事实**，不是重新激活旧会话的授权。未提交代码丢失不能靠Close恢复；现场仍在他机时必须用Transfer，不以远端Close绕过T-15.3/H-05。

### 5.3.2 授权持久化与persist-only（S-07）

1. 核实完整本地Close、Feature/Task/原Session、当前Owner、目标remote/branch。未作废的原Transfer先按H-04处理，不能通过Close消除冲突。部分Close写入不一致时STOP，由原合法执行者核实修复记录，不自动认领/代Close。
2. **单独请求Commit/Push授权**，用现有Feature `decisions.md` 记录确认人/时间、Feature/Task/Session、remote/branch、允许的操作、精确文件列表和已审核版本（关闭三文件可用SHA256绑定）。只批准Close不等于批准持久化。不得用普通例外绕过身份/版本/远端未知。
3. 最小集合：本Task、本Session、当前Handoff及授权Decision；本次必要Issue/Progress须逐个纳入授权。逐文件检查差异，只允许已审核文档，禁止代码、其他Session、未知路径。已存在无关暂存项保留，**不得git add -A/commit -a**；关闭文件本身有未审核暂存项则STOP，不撤销它们。新提交前确认本地branch与已fetch目标tip一致，防止带上未获授权的未Push历史。
4. 新关闭Commit采用 `docs(FEATURE-NNN): close SESSION-YYYYMMDD-NNN`，该Session在目标历史中只产生一次该message。提交前无候选、提交后恰一个且对象完整。以选择性 `git commit --only ... -- <明确路径>` 提交，再独立核验diff-tree和三记录，不修改原Transfer历史。当前Handoff product-docs仍PENDING，**不生成Transfer/SELF**。
5. 实际Commit后读取SHA，并在报告/后续独立审计记载；**不预填承载记录自身SHA，不把预计Push写成PASS**。关闭文件内旧NOT RUN只表示其带时间的关闭写入时观测，当前事实必须重算；若追加持久化审计须单独获准，不冒充原关闭Commit。
6. 获授权后只正常Push这个明确关闭Commit至指定branch；推送前核验远端Owner/原Session与原已观察事实不冲突、目标tip为关闭Commit祖先。拒绝、分叉、远端未知时STOP，不reset/rebase/merge/force。无关后续HEAD不是授权推送对象。
7. Push后重新fetch/ls-remote及SHA祖先检验，回读最新三记录；另独立副本验证。远端新增Owner或状态变化必须如实报告，不能以历史关闭Commit存在宣称“当前可认领”。
8. **persist-only补做**：已CLOSED，不再执行Close或改为ACTIVE，不新建Session/抢Owner；原执行者或获明确授权的维护执行者只处理已核实文档的持久化。已创建关闭Commit按原完整SHA/唯一message和内容复核，仅重推原对象；确认已包含则无操作成功，不重复Commit。关闭内容/授权版本变化、候选不唯一、SHA未知、旧Owner冲突则STOP，重新审核独立补记方案，不能覆盖旧关闭Commit或创建同ID第二个关闭Commit。

### 5.3.3 Start/Resume对Close的读取边界（S-08）

normal-reclaim在任何接管写入之前，显式fetch指定product-docs remote/branch，读取**同一最新tip**的Task/原Session/Handoff并独立核对身份。该tip必须含真实关闭事实（CLOSED、Owner空、Task=IN_PROGRESS/BLOCKED、完整PENDING现场）；本地CLOSED不能覆盖远端ACTIVE或已有Owner。fetch失败/引用不明/历史异常/三记录不一致即STOP，不自动选HEAD、切分支或覆盖文件。

还须满足T-15.3全部现场/依赖条件：本地docs在正确branch、与所观察tip一致、没有未处理修改/暂存项；各代码仓库分支/SHA/工作区与关闭现场一致。不能取得未提交代码或现场仍在原电脑时STOP，不以关闭Commit代替Transfer。通过后才能创建唯一新Session并修改Owner；原CLOSED不复活。

接管后Owner的持久化仍依T-15.3.5。这是Close的最新事实专属前置校验；通过后还须T-17普通Push竞争/独立确认才获得执行权限。4B的Close持久化事实与恢复规则不变，不新增锁/CAS/状态。

### 5.4 Transfer 与 Resume

跨 Session / 跨电脑移交按 `handoff.md` 的两阶段协议执行（PREPARING / COMPLETED，含持久化顺序规则 H-09）；新电脑接管按 `handoff.md` 的 Resume 校验执行。本规范只约束状态：Transfer COMPLETED 且 product-docs 最终 Push 成功后，原 Session 置 TRANSFERRED；接管方创建新 Session（新 ID）。原已 TRANSFERRED 的 B被作废时 **保持 TRANSFERRED**（不复活），按 S-09/H-14 恢复。原 ACTIVE 的缺陷 B仅能本人执行正常 S-07 Close；无B PREPARING放弃保持合法ACTIVE/Owner或随后本人正常Close，按H-04分流，不新增状态转换/代Close权限。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| Session 意外退出（无 Close） | Task Owner 保持不变；下次任何 Session 通过最新 Handoff + Git 现场判断续接方式；不得假装它正常关闭 |
| 两个 Session 均声称 Owner | 停止写入，用户裁决（见 `collaboration.md`） |
| 恢复时发现 Task 已被他人完成 | 本 Session 置 CLOSED，记录冲突到 `issues.md` |
| 恢复时 Git 现场与记录不符 | 停止，报告差异，不得 reset --hard |

---

## 7. 与其他规范的关系

- 认领与 Task 状态 → `task-management.md`
- 移交协议与 Handoff 内容 → `handoff.md`
- Git 现场检查与 WIP Commit → `git-workflow.md`
- 多 Session 分工 → `collaboration.md`
- Skills 形态（工具无关 `SKILL.md`）→ `docs/glossary.md` 与 Baseline §2.2

---

## 8. 示例

`features/auth/FEATURE-001-login/sessions/SESSION-20261118-001.md` 摘要：

```markdown
# SESSION-20261118-001

- **Status**: ACTIVE
- **Current Task**: TASK-001
- **Owner（工具）**: Claude Code @ PC-Company
- **Started**: 2026-11-18 10:15

## Checkpoints
### CP-3 2026-11-18 14:20
- 已完成：TASK-001-S1 用户表查询
- 未完成：TASK-001-S2 Token 校验
- 问题：无
- 下一步：实现 token 过期处理
```
