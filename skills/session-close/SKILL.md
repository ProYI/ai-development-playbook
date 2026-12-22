---
name: session-close
description: 正常结束一个 Session——检查 Git 现场与变更、记录未提交代码、更新 Task/Subtask 状态、释放未完成 Task 的 Owner（Task 保持 IN_PROGRESS/BLOCKED）、登记 Issue/Hotfix/设计变化、更新 Session 记录与 Handoff、标记 CLOSED。普通 Close 不自动 Commit/Push/Merge，不清理未提交修改。工具无关。
---

# Skill: session-close

## 1. 触发条件

**使用本 Skill 当**：
- 用户指示结束当前 Session。
- 当前 Task 的工作范围已完成（转入 Review 或 DONE），需要正常收尾。
- Session 即将达到上下文上限且不打算跨电脑移交。

**不使用本 Skill 当**：
- 需要跨电脑继续未完成工作 → 用 `session-transfer`（Close 会丢失跨电脑接力能力）。
- 只是中途保存进度 → 用 `session-checkpoint`。
- Session 已 TRANSFERRED / CLOSED → 不得再次 Close。

**是否需要用户发起**：是。Session 结束由用户决定；Agent 不得自行关闭用户仍在使用的 Session。

**前置状态**：本 Session 状态 ACTIVE（PAUSED/BLOCKED 需先恢复 ACTIVE 或由用户明确结束）。

## 2. 输入与上下文

**必须读取**：
- 本 Session 记录 `sessions/SESSION-ID.md`（含 Checkpoint 历史）。
- 当前 Task 文件（Subtask/测试/Push 状态）。
- `standards/session-lifecycle.md` §5.3（Close 流程）、规则 S-07/S-08；`standards/task-management.md` 规则 T-15（释放 Owner）。
- `templates/session.md`、`templates/handoff.md`。

**按需读取**：
- `issues.md` / `decisions.md`（本次产生的问题）。
- 相关仓库 Git 现场。

**需要检查的 Git 状态**：各相关仓库的分支、工作区、未提交变更（如实记录，不清理）。

**不需要**：读取全部 Git 历史。

## 3. 执行步骤

1. **检查 Git 现场与变更**：逐相关仓库记录分支、Commit、工作区状态、未提交文件（如实，不擅自清理，规则 S-07）。
2. **记录未提交代码**：将未提交修改写入 Handoff Working Tree（含文件清单与处理建议），不自动 Commit/Push/Merge。
3. **更新 Task/Subtask 状态**：如实更新 Subtask 状态、测试状态表（§5）、Push 状态表（§4.1）、变更记录（规则 T-07）。**不得将未完成 Task 标记 DONE**（规则 T-14）。
4. **释放未完成 Task 的 Owner**（规则 T-15.1）：Owner 置空并在 Task 变更记录登记释放原因与时间；**Task 保持 IN_PROGRESS / BLOCKED，不回退到 READY，不变更为其他状态**。
5. **登记 Issue / Hotfix / 设计变化**：记录来源、原因、影响（规则 E-03）；影响需求/架构/验收的须请求用户确认（规则 E-02）。
6. **更新 Session 记录**：按 `templates/session.md` §5 结束记录填写——结束方式=closed、结束时间、Task Owner 处理（正常 Close：未完成 Task 已释放 Owner、Task 保持 IN_PROGRESS/BLOCKED）、Git 现场；追加最终 Checkpoint。
7. **更新 Handoff**：刷新 `handoff.md` §1 当前现场快照（使下一个 Session 可在不依赖本 Session 的情况下接管）。**Git Snapshot 的 product-docs 行必须写 `PENDING`**（Close 不是 Transfer 完成态，不得写 `SELF`；代码仓库行仍写完整 40 位 SHA，见 handoff.md 规则 H-13）。
8. **一致性自检**：核对 Session / Task / Handoff / Git 现场一致，不一致则修正留痕。
9. **标记 CLOSED**：Session 状态置 CLOSED。以上只完成本地层，按S-07 §5.3.1分别汇报文档Commit、远端包含、独立副本可见（未做=NOT RUN，远端不可验证=UNKNOWN）。不得把本地关闭报告成远端关闭。
10. **可选授权持久化或persist-only**：只有开发者另行批准Commit/Push才执行下节；没有授权在本地Close后停止。

## 4. 输出要求

**落盘**：
- `sessions/SESSION-ID.md`：结束记录 + 最终 Checkpoint + 状态 CLOSED + 状态变更记录。
- `tasks/TASK-NNN.md`：Owner 释放、状态变更记录。
- `handoff.md`：§1 快照刷新。
- `issues.md` / `progress.md`：新问题与事件。

**汇报**：四层事实（本地Close / 文档Commit完整SHA / remote+branch包含 / 独立副本回读）及未提交代码不可跨机恢复的限制；Close 摘要（Task 状态、Owner 释放情况、未提交内容、Git 现场、遗留问题）、明确提示“Close ≠ 任务完成”。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| 工作区有未提交修改 | 如实记录于 Handoff，不清理、不自动 Commit（规则 S-07） |
| Task 未完成但用户要求标 DONE | 拒绝，说明 T-14 条件未满足（规则 E-01） |
| 发现影响需求/架构的问题 | 登记 Issue + Decision，请求用户确认（规则 E-02） |
| Session 与 Task 状态不一致 | 以 Git + Handoff 为准修正，留痕 |
| 用户实际想跨电脑继续 | 提示改用 `session-transfer`，不要用普通 Close |

## 6. 完成条件

全部满足：
1. Git 现场与未提交内容已如实记录（未清理）。
2. Task/Subtask 状态如实更新，未完成 Task 未被标 DONE。
3. 未完成 Task 的 Owner 已释放，Task 保持 IN_PROGRESS/BLOCKED。
4. Issue/Hotfix/设计变化已登记。
5. Session 记录与 Handoff 已更新。
6. 一致性自检通过。
7. Session 状态 = CLOSED。
8. 四层持久化事实分别报告；本地Close完成不以远端PASS为前提，授权持久化成功则另外满足S-07的Commit/包含/回读证据。

**Close ≠ 任务完成**（规则 S-07）；**CLOSED 与 TRANSFERRED 不得混淆**（规则 S-03/S-08）。

## 7. 禁止行为

- 不得自动 Commit / Push / Merge（规则 S-07）。
- 不得清理未提交修改。
- 不得将未完成 Task 标记 DONE（规则 T-14、E-01）。
- 不得将 CLOSED 与 TRANSFERRED 混淆。
- 不得因 Session 结束就把 Task 回退到 READY 或标 DONE（Task 保持 IN_PROGRESS/BLOCKED）。
- 不得用普通 Close 替代跨电脑 Transfer。
- 不得隐瞒未完成事项或新增问题（规则 E-03）。

## 8. 与其他 Skill 的关系

- 前置：`session-start` / `task-execution`。
- Close后只有满足S-07/S-08远端关闭事实和完整现场，才可通过 `session-start` normal-reclaim；本地CLOSED/远端ACTIVE期间不得接管。
- 跨电脑接力不 Close，改用 `session-transfer`。

### R2 范围补充：只由原会话执行合法 Close

原ACTIVE的已Push缺陷B按H-04作废时，只有原会话本人可以在完整原现场执行上述Close（含最终Checkpoint、真实现场、Owner释放和PENDING快照），不得改成TRANSFERRED或让新Agent代写本Session记录。原已TRANSFERRED不可Close/复活；PAUSED/BLOCKED仅满足S-05才先恢复ACTIVE。原会话不可续、身份/Owner/原现场不明STOP。

无B PREPARING放弃本身不要求Close；若用户另外选择结束，原本人按本Skill正常Close。作废/Close本地写入不等于远端可见，Commit/Push另获授权；下游只在真实Close与完整现场可读取时normal-reclaim，不以作废绕过跨电脑Transfer。本补充不实现Batch4B远端Close机制。

## 9. Batch4B 授权持久化 / persist-only可执行步骤

权威为session-lifecycle.md §5.3.1～3，不定义新状态；本节不是调用测试Runner的生产入口。

1. **选择入口**：ACTIVE原本人按§3 Close；已CLOSED直接persist-only，不重复Checkpoint/Owner释放，不复活。身份/Owner/现场不明确、未作废原Transfer未处理、局部Close不一致先STOP。原他机现场丢失不得冒充可恢复。
2. **明确版本与授权**：定位workspace的product-docs，确认Feature/Task/原Session、remote名称和branch。展示 `git diff HEAD -- <精确文档路径>` 和必要文件，记录现有decisions.md中的确认人/时间/身份/remote/branch/操作/允许文件及审核后的SHA256。三核心文件=Task/原Session/Handoff，另Decision与必要记录逐项授权；不允许其他Session或代码。
3. **核查Index和目标tip**：`git diff --cached --name-only`；关闭文件已有未审核暂存项则STOP，不撤销。无关暂存项保留。显式 `git fetch "$remote" "+refs/heads/$branch:refs/remotes/$remote/$branch"`；新提交前本地branch正确、HEAD等于该tip，否则STOP交用户。禁止add -A/commit -a/自动merge。
4. **新Commit与旧Commit分流**：
   - 新Close：目标历史无相同完整message候选；按下例选择性提交，实际读取C SHA；diff-tree必须仅含授权集合，真实C中的Task/Session/Handoff身份、CLOSED、Owner释放、PENDING一致。
   - persist-only：以先前完整C SHA或该Session唯一精确message定位；候选0/多个、内容/已批准版本不等即STOP，**不回退HEAD**。C已存在不再次commit，旧C不amend/revert/删除。同ID第二关闭Commit禁止。

```bash
# 所有变量/路径已通过上述检查和用户逐文件授权，以下不是一键自动运行。
# feature_dir 形如 features/<group...>/FEATURE-001-<slug>
paths=("$feature_dir/tasks/$task.md" "$feature_dir/sessions/$session.md" "$feature_dir/handoff.md" "$feature_dir/decisions.md")
message="docs($feature): close $session"
git commit --only -m "$message" -- "${paths[@]}"    # 仅新Close且已获Commit授权
C=$(git rev-parse --verify 'HEAD^{commit}')           # 仅紧接已核实的这个新Commit
# git show -s --format=%B "$C"; git diff-tree --no-commit-id --name-only -r "$C"
# 独立git show "$C:<Task/Session/Handoff路径>"核对，不把命令返回0当验收。
```

5. **Push和复验**：另获Push授权；先fresh fetch/ls-remote核对远端tip、Owner/原Session，与C有合法祖先关系，没有未知历史。仅推明确C：`git push "$remote" "$C:refs/heads/$branch"`；HEAD若含无关后续Commit不能推HEAD。拒绝/分叉/未知STOP，不强推，不撤销本地CLOSED。
6. **独立证据**：重新显式fetch、ls-remote确认同一观察tip，`git merge-base --is-ancestor "$C" "refs/remotes/$remote/$branch"`；回读同tip三文档（历史包含不等于当前Owner空）。记录C、remote/branch、实际Push退出和各层状态。另一工作副本fresh clone/fetch再检查同C与最新记录；没执行独立副本就NOT RUN。
7. **失败与重试**：Commit失败保持本地Close、原Index/用户修改；Push失败保持CLOSED和原C，远端可能仍ACTIVE，不让别的Session接管。已CLOSED后用户可授权维护者仅补做Commit/Push；有C只重推C，已包含则幂等成功。不修改Session内容/再释放Owner、不重复生成C。内容/授权版本/Owner变化、SHA未知/多候选STOP重新审核，不能用新message冒充第二次Close。
8. **后续Start/Resume**：报告何时可在完整现场normal-reclaim；当前远端ACTIVE/旧Owner必STOP。原TRANSFERRED不属于普通Close接管，不绕过SELF/Q7/Q8。不承诺4C的同时认领互斥。

关闭记录内“NOT RUN”等带时间观察是历史事实；后续报告通过实际Git重算，不为了写入自己的SHA创建SELF或循环提交。正式测试模型只在docs/batch4证据目录用于验证，不是此Skill依赖的生产CLI。
