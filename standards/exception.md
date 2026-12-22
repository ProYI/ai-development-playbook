# Exception — 异常、Hotfix 与人工决策边界规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §10
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义开发过程中发现的问题如何分类处理（直接修复 / Hotfix / Issue / 决策记录），划定 AI 不得擅自决策的边界，并定义异常恢复与人工审批流程。

**适用范围**：所有 Feature 开发、Session 执行、Git 操作中发现的异常与问题。

---

## 2. 核心概念

问题分类（Baseline §10 唯一权威分类）：

| 类别 | 定义 | 记录位置 |
|---|---|---|
| Task 内问题 | 当前 Task 范围内的问题 | Task 文件 / progress.md |
| Hotfix | 当前任务外的紧急问题，独立任务 | `tasks/` 下 HOTFIX-NNN Task + `issues.md` 登记 |
| Issue | 不紧急的问题 | `issues.md` |
| Decision | 重要设计变化 | `decisions.md`（含依据与批准人） |

ID 格式：`ISSUE-NNN`、`HOTFIX-NNN`（Feature 内递增）。Blocker：阻塞 Task 的 Issue/事件，与 Task 状态 BLOCKED 配合使用。

---

## 3. 人工决策边界（AI 禁止清单）

**规则 E-01**：AI 不得擅自：

1. 扩大需求范围；
2. 修改验收标准；
3. 修改已确认架构；
4. 改变公共接口契约；
5. 覆盖用户本地修改；
6. 将未执行测试标记为 PASS；
7. 将未完成任务标记为 DONE。

**规则 E-02（必须上报）**：发现影响需求、架构、接口或验收标准的问题时，AI 必须记录（Issue + 说明影响面）并请求用户确认，不得先斩后奏。

**规则 E-03（不隐瞒）**：发现新的 Hotfix、Issue、Subtask 或设计变化时，必须记录其**来源**（哪里发现）、**原因**和**影响**（波及的 Task/契约/验收标准）；不得为完成任务而隐瞒新增问题。

**规则 E-04（用户批准形式）**：用户批准可以是对话中明确同意，但必须被 AI 落盘到 `decisions.md`（含日期、决策、批准人）；未落盘的口头批准不得作为执行依据。

---

## 4. Hotfix 流程

1. 发现紧急问题（当前任务外、影响线上或阻塞他人）。
2. 登记 `issues.md`（来源、原因、优先级、关联问题）。
3. 创建独立 HOTFIX Task（`tasks/HOTFIX-NNN.md`，Repository、优先级、来源 Issue ID）。
4. 用户确认后执行（分支规则见 `git-workflow.md` 规则 G-02）。
5. 完成后在 issues.md 关闭对应条目。

**规则 E-05**：Hotfix 是独立任务，必须记录来源、原因、优先级和关联问题；不得夹带在其他 Task 的提交中静默完成。

**规则 E-06（HOTFIX 与 TASK 的 ID 唯一性与引用）**：

1. HOTFIX Task 与普通 Task 共用 `features/[<group>/...]FEATURE-NNN-<slug>/tasks/` 目录、`templates/task.md` 模板和 Task 状态机（`task-management.md` §3），Repository 字段同样必填。
2. 文件命名：普通 Task 为 `TASK-NNN.md`，Hotfix Task 为 `HOTFIX-NNN.md`；两套前缀字符串不同，天然不冲突，**编号各自独立从 001 递增**（允许 TASK-001 与 HOTFIX-001 并存，二者是不同任务）。
3. 唯一性范围：同一 Feature 目录内；引用（`Depends On`、commit scope、Review、Handoff）一律使用完整 ID 字符串，禁止缩写为纯数字或混用前缀。
4. Commit scope 规则同步：`fix(HOTFIX-001): ...` 是合法 scope（`git-workflow.md` 规则 G-03 的 Task/Feature/Hotfix ID 即包含此格式）。
5. 原 **规则 E-06（审批未落盘前 Task 置 BLOCKED）顺延为规则 E-07**，内容不变。

---

## 5. 异常恢复

| 场景 | 恢复规则 |
|---|---|
| Session 意外中断 | 读取最新 Handoff + Task 状态 + Git 现场判断续接；不依赖聊天记录（见 `session-lifecycle.md` §6） |
| Transfer 中断 | 保留 PREPARING，按 `handoff.md` 规则 H-04 恢复原 Transfer |
| Git Push 失败 | 如实记录 Push Status；不重置、不 force push（`git-workflow.md` 规则 G-05） |
| 分支分叉 | 停止，报告双方 HEAD，用户处理 |
| Task 长期 BLOCKED | 升级 Blocker，用户决定继续 / 裁剪 / 取消（取消走 CANCELLED 状态） |
| 文档与实际状态不一致 | 以 Git + Handoff 为事实来源修正，修正过程留痕 |

---

## 6. 人工审批流程

需要用户审批的事项模板：

```markdown
## 审批请求（记录于 decisions.md）
- 日期：2026-11-18
- 事项：TASK-003 需要修改登录接口契约（contracts/login-api.md）
- 原因：原契约缺少 refresh_token 字段
- 影响：backend-user、frontend-web 两个 Task 的验收标准需同步修订
- 决策：[批准 / 驳回 / 需更多信息]
- 批准人：用户
```

**规则 E-07**：审批未落盘前，相关 Task 应置 BLOCKED（等待决策），不得带疑推进。

---

## 7. 与其他规范的关系

- 问题影响 Task 状态时 → `task-management.md`
- Session 异常 → `session-lifecycle.md`、`handoff.md`
- Hotfix 的 Git 规则 → `git-workflow.md`
- Review 不通过的整改 → `workflow.md` 规则 W-09

---

## 8. 示例

**Issue 示例**（`issues.md`）：

```markdown
## ISSUE-003
- 日期：2026-11-18
- 来源：TASK-001 开发中发现
- 描述：登录失败时错误码不统一
- 优先级：低（非紧急）
- 状态：open
- 关联：TASK-001
```

**Hotfix 示例**：线上登录接口 500 → 登记 ISSUE-007（优先级紧急）→ 创建 `tasks/HOTFIX-001.md`（来源 ISSUE-007，Repository: backend-user）→ 用户确认 → `hotfix/HOTFIX-001-login-500` 分支修复 → 完成后 ISSUE-007 置 resolved。
