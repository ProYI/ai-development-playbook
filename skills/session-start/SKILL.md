---
name: session-start
description: 在新的 Coding Session 中建立可靠的执行上下文——识别 Workspace 与 Feature/Task、判定接管路径（新认领 / normal-reclaim / 需 session-resume）、检查 Git 现场、创建 Session 记录或完成接管登记、确认工作范围与 Owner。工具无关。
---

# Skill: session-start

## 1. 触发条件

**使用本 Skill 当**：
- 开始一个新的 AI 编码会话，需要建立执行上下文。
- 用户指示“开始 / 接手 TASK-NNN”。
- 在新电脑上准备恢复一个已 Transfer 的工作（此场景本 Skill 判定后转交 `session-resume`）。

**不使用本 Skill 当**：
- 当前 Session 已 ACTIVE 且上下文已建立 → 直接用 `task-execution` 或 `session-checkpoint`。
- 已明确是接手一个 COMPLETED 的 Transfer → 直接用 `session-resume`（本 Skill 会识别并转交）。
- 需要移交当前工作 → 用 `session-transfer`。

**是否需要用户发起**：通常由用户指示开始；本 Skill 不得自行启动新会话去认领未经指派的 Task。

**前置状态**：无；本 Skill 是其他 Session Skill 的入口。

## 2. 输入与上下文

**必须读取**：
- 当前 Workspace 根与 `workspace.yaml`（定位 product-docs 与代码仓库路径）。
- 目标 Feature 目录：`requirement.md`、`design.md`、目标 `tasks/TASK-NNN.md`。
- `sessions/` 目录已有记录（用于 Session ID 查重，规则 S-01）。
- 最近 `handoff.md`（如存在）。
- `standards/session-lifecycle.md` §3/§5、`standards/task-management.md` 规则 T-09/T-15、`docs/glossary.md`。

**按需读取**：
- `issues.md`、`decisions.md`（与本 Task 相关的未决项）。
- 相关仓库的 Git 现场（当前分支、工作区、远端差异）。

**需要检查的 Git 状态**：
- 目标仓库当前分支是否为对应 Feature 分支（`feature/FEATURE-NNN-<slug>`）。
- 工作区是否干净（不干净时识别既有修改归属，规则 G-08）。
- 本地与远端差异（`git status` + `git rev-parse @{u}`，不切换分支、不 fetch 全历史）。

**不需要**：读取所有历史对话/Checkpoint或无关仓库；产品级Session索引和基本身份查重必须执行，不等于读取全部历史。

## 3. 执行步骤

1. **识别 Workspace 与 Product**：确认当前目录是 Workspace 根，定位 `workspace.yaml` 与 product-docs 路径。缺失则报告，不猜测。
2. **确认 Feature 与 Task**：从用户指派或最近 Handoff 确定目标 FEATURE-NNN 与 TASK-NNN。读取 requirement/design/Task 文件。
3. **选择候选 Session ID（不写文件）**：按 `SESSION-YYYYMMDD-NNN` 格式，检查所有Feature的Session索引/基本身份记录保证同一产品内唯一（规则 S-01），不得只靠时间戳。
4. **判定接管路径**（决策树，依据 `task-management.md` 规则 T-15.2）：

   读取目标 Task 的 `Owner` 与 `Status`，以及原 Owner Session 的状态：

   - **Task=READY，Owner 空** → 新认领：校验依赖 Task 已 DONE（规则 T-09）→ 暂定new路径；不写Owner/Session，继续全部preflight后§3c。
   - **Task=IN_PROGRESS/BLOCKED，Owner 空**：
     - 原 Session **CLOSED** → **normal-reclaim**：执行 §3a 常规认领校验。
     - 原 Session **TRANSFERRED**，且最近 Transfer 记录**未作废** → **不得 normal-reclaim**，转交 `session-resume`（跨电脑接力必须用两阶段协议）。
     - 原 Session **TRANSFERRED**，且最近 Transfer 记录含 `- 作废: CANCELLED` → **`transfer-cancel-reclaim`**（§3b）：既不是 normal-reclaim（原 Session 非 CLOSED），也不是 Resume（Transfer 已作废）。
     - 原 Session **ACTIVE/PAUSED** → **停止**，报告双写风险，请用户裁决。
     - 原 Session **不存在/状态无法确认** → **停止**，请求用户确认。
   - **Task=IN_PROGRESS/BLOCKED，Owner=`pending-transfer`** → 说明 Transfer 未完成或未作废干净：先判定最近 Transfer 是否为有效 COMPLETED（→ 转 `session-resume`）或已作废（→ H-04核对原真实状态；原TRANSFERRED合法释放才§3b，原ACTIVE仅本人合法Close后§3a）；两者都不成立 → 停止报告，**不得**直接改写 Owner。
   - **Task=其他状态**（DONE/CANCELLED/REVIEW）→ 停止，报告不可认领。

5. **§3a normal-reclaim 常规认领校验**（仅原 Session CLOSED 时；先完成，后认领/创建记录）：
   - 按session-lifecycle.md §5.3.3，显式fetch明确product-docs remote/branch（非猜测origin/@{u}），读取同一最新tip的Task/原Session/Handoff及关闭版本。核实身份、原CLOSED、Owner空、状态可认领；仅本地CLOSED/远端ACTIVE时STOP，提示原Close的授权persist-only，不能新建Session。
   - 本地docs当前branch/HEAD必须等于观察tip且无未处理工作区/暂存项；代码分支/SHA/工作区与关闭记录一致，未提交内容仍在他机或依赖未确认则STOP。任何失败发生在Owner写入和Session文件创建之前；不自动sync/reset/切分支。
   - 新 Session 已能读取最新 Task / Session / Handoff / Git 现场（规则 T-15.3）。
   - Handoff 的 Git Snapshot 与各仓库实际现场一致（分支一致；工作区差异如实核对）。
   - 依赖满足情况以 Handoff + Task 文件为准。
   - 校验通过 → 仅确认normal-reclaim前置；到§3c准备候选、持久化并确认后才开工。
6. **检查 Git 现场**：确认分支正确、工作区状态已知。发现用户未提交既有修改 → 报告请用户确认归属（规则 G-08），不混杂。

### §3b transfer-cancel-reclaim（Transfer 作废后的恢复性认领）

> 适用：原 Session `TRANSFERRED` + 最近 Transfer 记录含 `- 作废: CANCELLED`。规则见 `handoff.md` H-14、`task-management.md` T-16、`session-lifecycle.md` S-09。

1. **逐项核对前置条件**（缺一即停止）：
   - 作废标注可读，且登记的 `B Commit` 为完整 40 位 SHA；
   - Task 状态 ∈ {IN_PROGRESS, BLOCKED} 且 **Owner 为空**；
   - 原 Session = TRANSFERRED（不得 ACTIVE / PAUSED）；
   - `decisions.md` 有本 Task 的恢复授权（授权人、时间、Task ID、被作废 Transfer ID、新 Session ID、恢复范围）。
2. **确认旧 Transfer 与旧 B Commit 均保留**：不得删除、不得 revert；旧 B 的 SHA 只作为「已作废的历史」记录，**不得**用作新 Transfer 的任何字段。
3. **登记计划**：确定来源 `transfer-cancel-reclaim`、被作废 Transfer ID、原 Session ID与新唯一ID；Task状态不变。所有前置与授权通过后在§3c才写候选，不在此处抢Owner。
4. **明确后续动作**：本次工作必须开启**新 Transfer ID**（A1 起重新采集基线），新记录加 `- Supersedes: TRANSFER-NNN（CANCELLED）`。
5. **不得**：复活旧 Session；用 normal-reclaim 代替本路径；用 Resume 代替本路径；复用旧 Transfer ID。
6. 返回§3c；不在本分流单独创建Session或开工。

### §3c 共用认领确认（T-17；new / normal-reclaim / transfer-cancel-reclaim）

1. 完成所有前置，包括§3a/§3b对应门槛、代码现场/依赖、产品级唯一ID；明确执行环境（工具+电脑+独立会话实例；同机不同会话也不能共用同一字符串）、权威remote/branch、精确文档集合和Commit/Push授权。无授权仅preflight，不写候选、不自动开工。
2. 从Playbook根调用只读机械入口（显式变量来自实际配置/原协议校验，不能猜origin/HEAD；每个代码repo补`--code-repo ROOT BRANCH FULL_SHA`）：

   ```bash
   python3 scripts/claim-check.py preflight --docs "$DOCS" --remote "$REMOTE" --branch "$BRANCH" \
     --feature "$FEATURE" --task "$TASK" --session "$SESSION" --executor "$EXECUTOR" \
     --expected-owner "$EXPECTED_OWNER"
   ```

   返回PASS只是机械证据，`write_permission=false`是刻意的：脚本不代替§3a/§3b/授权或完整生命周期。FAIL/UNKNOWN/BLOCKED均STOP，无接管写入。
3. 在获准隔离副本，从该观察tip按模板准备本Task/新Session（候选ACTIVE、确认NOT RUN）、来源变更行及明确获准记录。提交前审核`git diff`与`git diff --cached`，只显式暂存本次授权文件；不使用`git add -A`，不混代码/其他Session/用户暂存。真实提交subject `docs(FEATURE-NNN): claim TASK-NNN SESSION-YYYYMMDD-NNN`，保存实际C及父tip；未确认前无执行权限。
4. 以同参数运行`claim-check.py candidate --base "$BASE" --claim "$C"`；额外被授权且实际修改的handoff/decisions/progress分别传`--record`，实际集合必须精确一致。tip变化或任一失败STOP；不自动rebase/merge旧候选。
5. 在具体授权内普通`git -C "$DOCS" push "$REMOTE" "$C:refs/heads/$BRANCH"`。**不凭退出码开工**：同参数运行`claim-check.py verify --base "$BASE" --claim "$C"`，fresh独立定位/回读当前Owner/Session/执行环境；任何UNKNOWN/FAIL均无权限。再确认全部专属前置仍成立，才按T-17取得本次执行权限、转task-execution。
6. 响应中断/崩溃只复验原C；冷副本可不传C/base，verify按唯一精确认领subject和真实父提交定位，缺失/多候选/明确SHA不匹配都STOP，不回退HEAD。不同执行者不能复制原执行环境冒用；按原合法恢复路径。候选拒绝保留，不清理用户目录、不重写Owner、不创建第二认领提交。


## 4. 输出要求

**落盘**：
- `sessions/SESSION-YYYYMMDD-NNN.md`（新建或接管登记，状态 ACTIVE）。
- `tasks/TASK-NNN.md`：Owner 字段、状态变更记录（认领/接管来源）。
- 必要时 `handoff.md`（接管时如现场有变化，刷新快照）。

**汇报**：Session ID、接管路径（new / normal-reclaim / transfer-cancel-reclaim / 转 resume）、目标 Task、Git 现场摘要、待用户确认项。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| workspace.yaml / product-docs 缺失 | 停止，报告，不猜测路径 |
| Task 不可认领（状态/Owner 不符） | 停止，报告原因 |
| 原 Session 状态无法确认 | 停止，请求用户确认（规则 T-15.2） |
| 原 Session ACTIVE/PAUSED 但 Owner 空 | 停止，报告双写风险 |
| Handoff 与 Git 现场不一致 | 停止，报告差异，不 reset --hard |
| 目标分支不存在 | 报告，请用户确认是否创建 |
| 工作区有用户未提交修改 | 报告归属，请用户确认（规则 G-08） |

## 6. 完成条件

全部满足：
1. Session ID 已创建且唯一（查重通过）。
2. 接管路径已正确判定并执行（新认领 / normal-reclaim / transfer-cancel-reclaim；TRANSFERRED 转 resume；已作废转 §3b）。
3. Session 记录落盘，状态 ACTIVE。
4. Task Owner 已更新为本 Session ID，变更记录已登记。
5. Git 现场已检查，异常已报告或处理。
6. 工作范围已向用户确认。
7. T-17普通Push及独立fresh确认通过、实际C与最新Owner/Session/执行环境一致；所有专属前置PASS后才允许开工。本地ACTIVE/Owner不是完成条件。

## 7. 禁止行为

- 不得自动恢复一个已 TRANSFERRED 的旧 Session（规则 S-03）。
- 不得通过 normal-reclaim 接管跨电脑未完成的工作（原TRANSFERRED未作废只能Resume；已Push B作废且原TRANSFERRED才 `transfer-cancel-reclaim`）。
- 不得把 `pending-transfer` 当成真实 Owner 继续执行，也不得未经 H-14 前置条件就直接改写它。
- 不得把 `transfer-cancel-reclaim` 描述成 normal-reclaim 或 Resume（三者前置条件互斥）。
- 不得在原 Session 状态不明时强行认领 Task。
- 不得跳过接管前的最新 Task/Session/Handoff/Git 现场重读。
- 不得为建立上下文扫描全部 Git 历史。
- 不得擅自切换用户正在使用的分支或 reset 工作区。
- 不得将未认领的 Task 标记 IN_PROGRESS。

## 8. 与其他 Skill 的关系

- 入口 Skill；完成后转入 `task-execution`。
- 判定为 Transfer 接管时转交 `session-resume`。
- 执行中保存进度用 `session-checkpoint`；结束用 `session-close`；跨电脑移交用 `session-transfer`。

### R2 认领来源补充（H-04/H-14/T-15/T-16）

- 在任何创建/认领前核实作废来源、有无已Push B、原Session真实状态及原写者停止确认。
- 原TRANSFERRED+可独立绑定已Push B作废：§3b。Q4错误Status=PREPARING不改历史字段，也不能把无B PREPARING套用§3b。
- 原ACTIVE的缺陷B不能直接接管；仅原会话本人完整Close、合法释放后，在完整原现场§3a；原会话失联/PAUSED不满足S-05则STOP。
- 无B PREPARING放弃仍属于原合法ACTIVE/Owner，不创建新Session/不抢Owner；原本人Close后才§3a。
- 最新授权、作废B实际SHA/远端包含、现场、Session ID、Owner须独立核对；不得以来源标记/claim_route返回值替代完整校验。重复不得重新创建Session/覆盖新Owner；认领记录注明实际来源，并按具体授权持久化。

### Batch4B Close来源的远端检查

§3a是Close来源必经门槛，不能仅由claim_route字符串或本地CLOSED放行。原TRANSFERRED仍按原Resume/作废分流，不把Close持久化检查套成SELF授权例外。通过前不写Owner/Session；通过后仍按T-15.3.5处理Owner持久化，Close专属前置不等于竞争互斥；通过后执行§3c/T-17，不改变4B的Close持久化语义。
