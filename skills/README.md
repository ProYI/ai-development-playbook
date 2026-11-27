# Skills

工具无关的 `SKILL.md`（通用 Markdown 指令 + YAML frontmatter，不绑定 Claude Code/Codex；各工具只提供适配说明，不维护第二套核心流程）。

| Skill | 触发摘要 | 职责 |
|---|---|---|
| feature-planning | 用户发起新 Feature 立项 | 需求→设计→契约→Task 拆分→依赖/并行/风险，产出待审批方案 |
| task-execution | Session 已认领 Task | 执行 Subtask：改码→测试→登记问题→更新进度 |
| session-start | 新会话建立上下文 | 判定接管路径（新认领/normal-reclaim/转 resume）、检查 Git、认领 |
| session-checkpoint | 重要节点保存进度 | 阶段快照，不释放 Owner、不 Close、不自动 Commit/Push |
| session-close | 用户结束 Session | 释放 Owner（Task 保持 IN_PROGRESS/BLOCKED）、更新 Handoff、置 CLOSED |
| session-transfer | 跨电脑移交 | A1/A2/B 两阶段协议 + H-10 恢复，仅最终 Push 成功才 TRANSFERRED |
| session-resume | 接管已 COMPLETED 的 Transfer | 全量校验（COMPLETED、SHA、分支、Owner），不 reset --hard |
| code-review | Task 进入 REVIEW | 独立审查；PASS 只表示 Review 通过，DONE 须满 T-14 |

每个 Skill 含八段：frontmatter / 触发条件 / 输入与上下文（按需读取）/ 执行步骤 / 输出要求 / 异常处理 / 完成条件 / 禁止行为。

Session 生命周期状态转换：新建→ACTIVE；checkpoint→ACTIVE；close→CLOSED；transfer(B 成功)→TRANSFERRED；resume→新 ACTIVE 接管（旧 Session 不可复活）。
接管路径：原 Session CLOSED→normal-reclaim；TRANSFERRED→只能 Resume；ACTIVE/PAUSED→禁止；不存在/无法确认→停止请求用户。
