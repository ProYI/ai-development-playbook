# Git Workflow — Git 协作规范

- **版本**：v0.1
- **依据**：Design Baseline v0.1 §8
- **状态**：正式规范
- **术语来源**：`docs/glossary.md`

---

## 1. 目的与适用范围

**目的**：定义多仓库环境下的分支策略、Commit 规范、WIP Commit、Push、Review 与 Merge 规则，保证代码事实来源始终是 Git，并防止任何自动化的破坏性操作。

**适用范围**：Workspace 内所有 Git 仓库（product-docs 与各代码仓库）。

**边界**：每个仓库独立 Commit、Push、Merge；多仓库之间不存在事务性提交（风险说明见实施报告）。

---

## 2. 核心概念

| 概念 | 定义 |
|---|---|
| Feature 分支 | 每个 Feature 在每个涉及仓库上使用 `feature/FEATURE-NNN-<slug>` 分支 |
| WIP Commit | 未完成代码的工作现场保存点，消息以 `wip(` 开头 |
| 干净工作区 | `git status` 无未提交修改 |

**规则 G-01**：分支名 = `feature/FEATURE-NNN-短横线小写描述`，例如 `feature/FEATURE-001-login`。各仓库同名对应。

**规则 G-02**：Hotfix 使用 `hotfix/HOTFIX-NNN-<slug>` 分支。

---

## 3. Commit 规范

采用简化 Conventional Commits，scope 使用任务 ID：

```text
wip(TASK-001): checkpoint before session transfer
feat(TASK-001): implement login API
fix(TASK-001): handle expired token
docs(FEATURE-001): update API contract
test(TASK-001): add login service tests
```

**规则 G-03**：type 限定为 `wip / feat / fix / docs / test / refactor / chore`；scope 必须是 Task/Feature/Hotfix ID。

**规则 G-04**：允许 WIP Commit 提交到远端 Feature 分支。WIP 规则：
1. WIP Commit 是工作现场保存点。
2. WIP 不代表任务完成。
3. WIP 不代表测试通过。
4. WIP 分支不允许直接合并主分支。
5. Handoff 必须记录真实测试状态。
6. 完成任务后正常进行 Review 和 Delivery。

---

## 4. Push / Review / Merge 规则

**规则 G-05（自动操作红线）**：AI 不得自动执行：
- `git reset --hard`、丢弃本地修改、覆盖未提交代码；
- 强制 Push（`--force` / `--force-with-lease` 均不允许自动执行）;
- Merge 到主分支（main/master）；
- 自动清理本地分支或工作区。

发现分支分叉时：先报告并等待用户处理。

**规则 G-06**：AI 可以在获得明确指令时执行的普通操作：add / commit（含 WIP）/ push 到 Feature 分支 / checkout 分支 / fetch。批量 Push（Transfer 场景）按 `handoff.md` 两阶段协议执行。

**规则 G-07（Review 与 Merge，按复杂度分级）**：Task 进入 REVIEW 后：
1. M / L 复杂度：按 `templates/review.md` 正式审查（需求、设计、验收标准逐条核对），每轮独立文件（`REVIEW-TASK-NNN-m.md`）；S 复杂度允许轻量自检记录于 Task 文件（见 `workflow.md` 规则 W-09）。
2. Review PASS → 仅表示 Review 通过；Task 进入 DONE 还须同时满足 `task-management.md` 规则 T-14 全部条件（含必要验收测试 PASS；Review 不能替代测试证据）。
3. Review 不通过 → Task 回 IN_PROGRESS，整改项记录在 Review 文件。
4. Feature 分支合并主分支由用户决策执行，AI 只能建议。

**规则 G-08（提交前检查）**：Commit 前检查 `git status`；如发现用户未提交的既有修改，先识别并向用户确认归属，不得混杂提交或覆盖。

**规则 G-13（WIP Commit 的修改归属与暂存安全）**：在执行 WIP Commit（含 Transfer A2 的 WIP）之前，必须按以下步骤确认修改归属，**不允许为了完成 Transfer 而牺牲 Git 安全**：

1. 执行 `git status`（建议 `git status --short`）查看工作区、暂存区与**未跟踪文件**。
2. 检查 `git diff`（未暂存）与 `git diff --cached`（已暂存）。
3. **未跟踪文件（风险 A）**：`git diff` 不会展示未跟踪文件内容，仅 `git status` 不能证明其归属。必须对准备纳入 WIP 的每个未跟踪文件检查实际内容与来源；**只有确认由当前 Session 创建且属于当前 Task 的文件**才允许暂存；来源不明或无法确认归属的未跟踪文件**不得纳入**。
4. **同一文件混合修改（风险 B）**：即使文件整体属于当前 Task，也可能同时包含当前 Session 修改与用户原有修改。若不同来源修改可区分，必须按修改块（hunk）选择性暂存（`git add -p <file>`）；**不得因文件整体属于当前 Task 就默认其所有修改都属于当前 Session**；无法可靠区分时**停止该文件暂存并请求用户确认**。
5. 只对**确认属于当前 Session** 的内容显式暂存：可整体安全暂存的已跟踪文件用 `git add <file>`；混合修改文件用 `git add -p <file>`；已检查内容的未跟踪文件用 `git add <confirmed-new-file>`。**不得使用 `git add -A` / `git add .` 或其他等价方式绕过归属检查**。
6. 暂存完成后**再次 `git diff --cached` 复核**，确认暂存内容未混入用户原有修改或来源不明内容，方可创建 WIP Commit。

**执行原则**：无法安全生成 WIP Commit 时，**停止 Transfer**，不得猜测或扩大提交范围。普通 Session Close 仍然不自动 Commit（规则 S-07）。Transfer 的 WIP Commit 必须同时遵循 G-08 与 G-13。

**规则 G-09（真实性）**：Handoff / Review / Delivery 中记录的测试状态必须真实（状态集合见 `task-management.md` §5.1）：NOT RUN、BLOCKED、FAIL 均不得视为 PASS；豁免须经用户批准并记录 decisions.md。AI 不得将未执行测试的内容标记为通过。

---

## 5. 多仓库协同

**规则 G-10**：一个 Feature 涉及多个仓库时，各仓库独立创建同名 Feature 分支、独立提交、独立推送；跨仓库一致性由 Handoff 的 Git Snapshot 记录和 product-docs 统一描述，不靠同时提交保证。**跨仓库 Snapshot 的一致性（代码仓库行 = 完整 40 位 SHA 且与 A2 目标 SHA 一致；product-docs 行：Transfer 完成态 = `SELF`、其他快照 = `PENDING`）由 `handoff.md` 规则 H-13 的 Pre-Commit / Post-Commit 校验强制检查，不依赖人工目视核对。**

**规则 G-11**：跨仓库接口契约变更（`contracts/`）必须先提交 product-docs，再变更各仓库实现；契约变更影响公共接口时须用户确认（见 `exception.md`）。

**规则 G-12**：仓库内部实现细节、数据库设计、编码规范、AGENTS.md 留在各代码仓库；product-docs 只保留跨仓库内容（归属表见 Baseline §3）。

---

## 6. 异常处理

| 异常 | 处理 |
|---|---|
| Push 失败（网络/权限） | 如实记录到 Handoff 的 Push Status；Transfer 保持 PREPARING（见 `handoff.md` H-03） |
| 本地与远端分叉 | 停止，报告双方 HEAD，等待用户处理 |
| 合并冲突 | 不自动解决涉及公共逻辑的冲突；解决后须 Review 并记录 |
| Handoff Snapshot 与各仓库实际目标 SHA 不一致 | Pre-Commit 校验 P3 拦截，不创建 B Commit（`handoff.md` 规则 H-13） |
| 暂存区混入无关文件 | Pre-Commit P9 精确集合校验拦截（不是「三类文件存在」即可） |
| 误将 WIP 合并主分支 | 记录事故 Issue，回退方案由用户决策 |

---

## 7. 与其他规范的关系

- Transfer / Resume 中的 Push 与 SHA 校验 → `handoff.md`
- REVIEW 状态与 Task 状态机 → `task-management.md`
- 仓库清单与同步脚本 → `workspace-management.md`
- Hotfix 任务模型 → `exception.md`

---

## 8. 示例

**跨仓库 Feature 提交序列**：

```bash
# backend-user 仓库
git checkout -b feature/FEATURE-001-login
git add src/auth/ && git commit -m "feat(TASK-001): implement login API"
git push -u origin feature/FEATURE-001-login

# product-docs 仓库
git checkout -b feature/FEATURE-001-login
git add features/auth/FEATURE-001-login/ && git commit -m "docs(FEATURE-001): update API contract"
git push -u origin feature/FEATURE-001-login
```

**Transfer 前 WIP（遵循 G-13，不得 `git add -A`）**：

> 以下为**示意命令序列，不是可不加判断自动执行的脚本**；每步须人工/Agent 判断归属后再执行。

```bash
# 1. 查看工作区、暂存区与未跟踪文件
git status --short
git diff
git diff --cached

# 2. 已跟踪文件：可整体安全暂存的按文件暂存
git add <confirmed-tracked-file>

# 3. 混合修改文件：按 hunk 选择性暂存（只选当前 Session 的修改块）
git add -p <mixed-file>

# 4. 未跟踪文件：已检查内容并确认归属的新文件
git add <confirmed-new-file>

# 5. 复核暂存内容未混入用户原有或来源不明修改
git diff --cached

# 6. 确认安全后创建 WIP Commit
git commit -m "wip(TASK-001): checkpoint before session transfer"
git push origin feature/FEATURE-001-login
# 然后将 Branch/SHA/Push Status 写入 handoff.md Git Snapshot
```

注意：`<confirmed-tracked-file>`、`<mixed-file>`、`<confirmed-new-file>` 仅代表已检查并确认归属的文件；任何无法确认归属的内容都不得提交；不得用 `git add -A`/`git add .` 绕过。
