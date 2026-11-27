# AI Development Playbook v0.1

# 实施目标与验收标准

- 版本：v0.1
- 文档类型：Implementation & Acceptance Criteria
- 依据：Design Baseline v0.1
- 执行者：AI Coding Agent
- 最终验收者：项目负责人（Human）

# 1. 项目实施目标

基于当前 Design Baseline v0.1，将设计方案转化为一套可以实际使用的个人 AI 研发协作工具集。

最终交付物包括：

1. 完整的研发流程规范。
2. 可直接复制使用的 Markdown 模板。
3. 可供不同 AI 编码工具使用的 Skills。
4. 多仓库 Workspace 配置规范。
5. Workspace 初始化、检查和安全同步脚本。
6. Session 暂停、关闭、跨电脑移交和恢复机制。
7. 完整的使用说明和验证案例。

最终目标不是生成一堆 Markdown 文件，而是让开发者能够在真实项目中使用这套规范，组织多个 AI Session 完成研发工作，并且可以在不同电脑、不同 AI 工具之间安全接力。

## 1.1 核心验收场景

必须能够完整支持以下场景：

**场景 A：单任务研发**

创建 Feature → 需求分析 → 技术设计 → Task 拆分 → Session 执行 → 测试 → Review → Delivery。

**场景 B：多 Session 协作**

一个 Feature 拆分成多个 Task，由多个 Session 分别执行，最终统一汇总和验收。

**场景 C：跨仓库研发**

一个 Feature 涉及多个 Git 仓库，Task 明确所属仓库，接口契约统一管理，最终完成跨仓库集成验收。

**场景 D：跨电脑 Session 接力**

公司电脑开发到一半 → WIP Commit → Push → Session Transfer → 家庭电脑 Resume → 继续开发 → 完成提交 → 公司电脑同步最新状态。

**场景 E：异常恢复**

在 Git 推送失败、本地存在未提交修改、Session 意外中断、仓库发生分支分叉等情况下，系统能够检测风险并停止危险操作，不破坏已有工作。

以上五个场景是最终验收的核心，不得仅以文件数量或目录结构作为完成依据。

# 2. 实施约束

Agent 必须遵守以下约束。

## 2.1 不得改变已确认的设计

以 `docs/design-baseline-v0.1.md` 为设计基线。

以下内容属于已确认决策：

- Playbook 与具体 AI 编码工具无关。
- Feature → Task → Subtask 是任务层级。
- Session 是执行载体，不属于任务层级。
- Task 与 Session 生命周期解耦。
- 一个产品对应一个独立 product-docs 仓库。
- 一个 Workspace 可以包含多个独立 Git 仓库。
- 允许 WIP Commit。
- Session Transfer 必须保存 Git Snapshot 和 Handoff。
- 多电脑恢复依靠 Git + Markdown，而不是聊天记录。
- 不自动 Merge 主分支。
- 不自动丢弃本地修改。
- 不构建复杂 Agent 编排平台。

如果 Agent 发现设计缺口，可以提出改进建议，但不得擅自改变基线。

## 2.2 保持工具无关

Skills 的核心逻辑应采用通用 Markdown 指令。

可以提供 Claude Code、Codex 等工具的适配说明，但不能让整个工作流依赖某个工具的专有能力。

## 2.3 控制复杂度

第一版不引入：

- 数据库任务管理系统。
- Web 管理后台。
- 多 Agent 编排框架。
- 分布式任务调度服务。
- 复杂的事件总线。
- 自动化 Git Merge 系统。

优先使用 Git、Markdown、YAML、Shell Scripts。

## 2.4 安全优先

任何可能导致代码丢失、覆盖、强制推送或错误接管的操作，都必须设置保护条件。

默认行为应当是安全停止，而不是猜测用户意图后继续执行。

# 3. 交付物与验收要求

## 3.1 正式规范 Standards

必须完成以下文件：

| 文件                    | 验收要求                                                   |
| ----------------------- | ---------------------------------------------------------- |
| workflow.md             | 完整定义研发阶段、流程入口、阶段产物和流转条件             |
| task-management.md      | 定义 Feature、Task、Subtask、状态机、Owner、依赖和认领规则 |
| session-lifecycle.md    | 定义 Session 状态、生命周期和 Start / Checkpoint / Close   |
| collaboration.md        | 定义多 Session 分工、Coordinator、并行规则和冲突处理       |
| git-workflow.md         | 定义分支、Commit、WIP、Push、Review、Merge 规则            |
| workspace-management.md | 定义 Workspace、workspace.yaml、多仓库初始化和同步规则     |
| handoff.md              | 定义 Handoff 结构、交接流程、Git Snapshot 和恢复规则       |
| exception.md            | 定义 Hotfix、Issue、Blocker、异常恢复和人工审批            |

每份规范必须包含：

1. 目的和适用范围。
2. 核心概念。
3. 状态或流程定义。
4. 执行规则。
5. 异常处理。
6. 与其他规范的关系。
7. 具体示例。

不接受只有概念解释、没有可执行规则的文档。

## 3.2 Templates

必须完成：

- requirement.md
- design.md
- task.md
- session.md
- handoff.md
- review.md
- delivery.md

验收要求：

1. 模板必须可以直接复制使用。
2. 必须包含明确的填写说明。
3. 必须有必填字段和可选字段区分。
4. 必须与正式规范的状态、字段和术语保持一致。
5. 必须提供合理的示例。
6. 不允许多个模板重复维护同一份事实。

特别关注：

- Task 模板必须记录所属 Repository。
- Session 模板必须记录 Session ID、当前 Task、Owner、状态。
- Handoff 必须记录 Git Snapshot。
- Delivery 必须记录验收结果和未解决事项。

## 3.3 Skills

必须实现以下 Skills：

| Skill              | 必须实现的能力                              |
| ------------------ | ------------------------------------------- |
| feature-planning   | 需求分析、设计辅助、Task 拆分和依赖检查     |
| task-execution     | 读取任务上下文、执行开发、记录进度和问题    |
| session-start      | 初始化 Session、检查 Git、认领 Task         |
| session-checkpoint | 保存阶段进度、风险和下一步计划              |
| session-close      | 自动检查现场、更新任务和文档、生成 Handoff  |
| session-transfer   | 提交 WIP、Push、记录 Git Snapshot、完成移交 |
| session-resume     | 检查 Transfer、恢复 Git 现场、接管 Task     |
| code-review        | 按需求、设计和验收标准审查代码              |

每个 Skill 必须：

1. 有清晰的触发条件。
2. 有明确的输入和输出。
3. 有具体执行步骤。
4. 有异常处理。
5. 有完成条件。
6. 能指导 AI 读取正确的上下文。
7. 不依赖完整聊天历史。
8. 不允许擅自修改需求和验收标准。

Skills 不应只是简单地把规范重新复制一遍，而应将规范转化为具体执行流程。

## 3.4 Scripts

必须实现：

- init-workspace.sh
- workspace-check.sh
- workspace-sync.sh

### init-workspace.sh

要求：

- 读取 workspace.yaml。
- 检查仓库路径。
- 克隆不存在的仓库。
- 检查已存在的仓库。
- 不覆盖已有目录。
- 不重置本地分支。
- 输出初始化结果。
- 出错时返回非零退出码。

### workspace-check.sh

要求：

- 检查配置文件是否合法。
- 检查所有仓库路径。
- 检查 Git 仓库是否有效。
- 检查当前分支。
- 检查工作区是否干净。
- 检查本地与远端分支差异。
- 检查未推送提交。
- 输出可读的检查报告。

### workspace-sync.sh

要求：

- 默认执行安全检查。
- 仅在工作区干净、分支明确、无分叉等安全条件满足时同步。
- 不自动丢弃本地修改。
- 不自动执行强制重置。
- 不擅自切换用户正在使用的分支。
- 遇到风险时停止并输出原因。

脚本必须能够在真实 Git 仓库中执行，不能只提供伪代码。

### 脚本工程要求

- 明确依赖环境。
- 提供错误处理。
- 支持路径中包含空格。
- 避免不安全的 Shell 字符串拼接。
- 不在脚本中硬编码仓库地址。
- 不执行未经授权的破坏性操作。
- 提供基本的自动化测试。

# 4. 核心机制专项验收

以下机制是整个 Playbook 的关键，必须重点测试。

## 4.1 Task 状态机

必须保证：

- TODO 可以进入 READY。
- READY 可以进入 IN_PROGRESS。
- IN_PROGRESS 可以进入 BLOCKED、REVIEW 或 DONE。
- BLOCKED 解除后可以恢复执行。
- REVIEW 不通过可以回到 IN_PROGRESS。
- DONE 不能被普通执行流程随意改回进行中。
- CANCELLED 不能被继续执行。

所有非法状态转换都必须有处理规则。

## 4.2 Session 状态机

必须保证：

- ACTIVE 可以进入 PAUSED。
- ACTIVE 可以进入 BLOCKED。
- ACTIVE 可以进入 TRANSFERRED。
- ACTIVE 可以进入 CLOSED。
- PAUSED 可以恢复 ACTIVE。
- BLOCKED 解除后可以恢复 ACTIVE。
- TRANSFERRED 不能自动恢复 ACTIVE。
- CLOSED 不能自动恢复 ACTIVE。

如果需要恢复已经关闭或移交的工作，必须创建新 Session 或执行明确的重新认领流程。

## 4.3 Session Transfer

Transfer 必须实现两阶段协议。

### 阶段 A：PREPARING

- 检查所有相关仓库。
- 保存未完成代码。
- 创建 WIP Commit。
- Push 相关分支。
- 记录每个仓库的 Branch 和 Commit SHA。
- 记录推送结果。

### 阶段 B：COMPLETED

只有全部相关仓库成功推送后：

- 更新 Task Owner。
- 更新 Session 状态。
- 更新 Handoff。
- 推送 Product Docs。
- 将 Transfer 标记为 COMPLETED。

如果任一仓库失败：

- Transfer 保持 PREPARING。
- 记录已完成和未完成的仓库。
- 不允许假装交接成功。
- 可以安全地恢复未完成步骤。

### 额外要求

必须考虑：

- 代码仓库推送成功，但 Product Docs 推送失败。
- 某个仓库已经推送，另一个仓库推送失败。
- 同一个 Transfer 被重复执行。
- 远端分支在交接期间发生变化。
- Session 在执行过程中异常退出。

Transfer 必须具备幂等性或明确的恢复策略。

## 4.4 Session Resume

必须检查：

- Transfer 是否 COMPLETED。
- Task 是否允许接管。
- 当前 Session 是否拥有认领权限。
- 本地工作区是否干净。
- 远端 Commit 是否包含 Handoff 记录的 Commit。
- 分支是否与预期一致。
- Handoff 是否完整。

任何关键检查失败都必须停止接管。

不得通过 `git reset --hard` 强行让本地状态匹配远端。

## 4.5 多电脑恢复

必须支持以下流程：

```
Computer A
  |
  | session-transfer
  v
Git Remote + Product Docs
  |
  | workspace-sync
  v
Computer B
  |
  | session-resume
  v
Continue Task
  |
  | session-close
  v
Git Remote + Product Docs
  |
  | workspace-sync
  v
Computer A
  |
  v
Read latest Handoff
Continue next stage
```

最终必须证明：

- 不依赖原电脑聊天记录。
- 不依赖原 Session 的上下文。
- 可以在新电脑恢复未完成任务。
- 原电脑可以安全同步新电脑完成后的状态。
- 不会因为旧 Session 恢复而产生双重写入。

# 5. 文档一致性验收

必须检查整个项目是否存在以下问题：

1. Task 状态定义在不同文档中不一致。
2. Session 状态定义不一致。
3. Skill 使用了模板中不存在的字段。
4. Handoff 与 Session 模板字段不一致。
5. Git 规范与 Transfer 流程冲突。
6. workspace.yaml 示例与脚本解析逻辑不一致。
7. README 中的使用方法与实际脚本不一致。
8. 已废弃的状态或术语仍在其他文档中出现。

要求：

- 建立统一术语表或统一引用来源。
- 对关键字段尽量使用统一命名。
- 避免多个文件维护相互矛盾的状态定义。
- 提供文档一致性检查方法。

# 6. 必须提供的测试案例

Agent 必须创建测试案例，并尽可能实际执行。

| 编号   | 测试场景                        | 预期结果                         |
| ------ | ------------------------------- | -------------------------------- |
| TC-001 | 初始化全新 Workspace            | 成功克隆配置中的仓库             |
| TC-002 | 再次初始化已有 Workspace        | 不覆盖已有仓库                   |
| TC-003 | Workspace 存在未提交修改        | 检查成功识别风险                 |
| TC-004 | 本地存在未推送提交              | 不自动覆盖                       |
| TC-005 | 本地与远端分支分叉              | 停止同步并报告                   |
| TC-006 | 单仓库正常 Transfer             | WIP Commit、Push、Handoff 成功   |
| TC-007 | 多仓库 Transfer                 | 全部仓库完成后才确认移交         |
| TC-008 | 中途某仓库 Push 失败            | 保留 PREPARING 状态              |
| TC-009 | 重复执行 Transfer               | 不重复破坏或重复错误认领         |
| TC-010 | 正常 Resume                     | 恢复正确的代码和任务状态         |
| TC-011 | Transfer 未完成时 Resume        | 拒绝接管                         |
| TC-012 | 本地有未提交修改时 Resume       | 停止自动恢复                     |
| TC-013 | 原电脑重新同步                  | 安全 Fast-forward 或明确报告冲突 |
| TC-014 | 已 TRANSFERRED Session 重新启动 | 不允许自动恢复写入权限           |
| TC-015 | Session Close                   | 正确更新任务、Session 和 Handoff |
| TC-016 | Review 不通过                   | Task 回到 IN_PROGRESS            |
| TC-017 | 跨仓库 Feature                  | 正确识别各 Task 的所属仓库       |
| TC-018 | Handoff 缺少 Commit SHA         | Resume 拒绝执行                  |

对于无法在当前环境真实执行的测试，必须标记为 NOT RUN，并解释原因，不得将其报告为 PASS。

# 7. 最终交付报告

Agent 完成实现后，必须生成：

```
docs/implementation-report.md
```

报告至少包括：

## 7.1 交付物清单

列出全部新增和修改的文件。

## 7.2 实现说明

说明每个规范、模板、Skill 和脚本实现了什么能力。

## 7.3 测试报告

使用以下状态：

- PASS：实际测试通过。
- FAIL：实际测试失败。
- NOT RUN：未执行。
- BLOCKED：因环境或依赖无法执行。

必须提供测试命令、执行结果和必要的日志摘要。

## 7.4 未完成事项

列出：

- 未实现的能力。
- 尚未验证的机制。
- 已知缺陷。
- 环境限制。
- 需要人工确认的设计问题。

## 7.5 风险说明

重点说明：

- Git 多仓库非原子提交问题。
- Session 并发认领风险。
- Session 异常退出问题。
- 跨电脑分支冲突问题。
- 自动化脚本的安全边界。

# 8. 最终验收等级

将完成质量分为三个等级。

## Level 1：文档完整

- 规范文件完整。
- 模板完整。
- Skills 文档完整。
- 示例完整。
- 术语和状态一致。

只能说明设计和文档完成，不能说明工作流可运行。

## Level 2：基础可用

- Shell Scripts 可以实际运行。
- Skills 可以指导 AI 完成对应流程。
- 基础 Git 操作通过测试。
- 单仓库 Session 生命周期可用。
- 基本的多仓库管理可用。

可以用于真实项目，但尚未证明完整的跨电脑接力可靠性。

## Level 3：端到端验收通过

- 单仓库任务完整运行。
- 多 Session 协作可运行。
- 跨仓库 Feature 可运行。
- WIP Commit 和 Transfer 可运行。
- 新电脑 Resume 可运行。
- 原电脑可以安全同步。
- 交接失败和 Git 冲突能够安全处理。
- 核心测试全部通过，未执行项有明确说明。

只有达到 Level 3，才能认为 v0.1 的核心目标已经完成。

# 9. Agent 执行要求

建议分阶段执行，不要一次性批量生成所有文件。

执行顺序：

1. 阅读 Design Baseline。
2. 检查当前项目目录。
3. 形成实施计划。
4. 完成 Standards。
5. 完成 Templates。
6. 完成 Skills。
7. 完成 Scripts。
8. 编写测试。
9. 执行测试。
10. 检查文档一致性。
11. 生成 implementation-report.md。

每个阶段完成后：

- 更新进度。
- 记录实际产物。
- 执行对应检查。
- 报告未解决问题。
- 不得将未测试的功能声明为完成。

如果发现设计基线存在矛盾或关键缺口，先停止相关实现并提出问题，不得自行改变架构。

# 10. 项目负责人最终验收原则

项目负责人不需要逐行阅读 Agent 生成的全部文档和代码。

但必须重点检查：

1. 核心设计有没有被擅自改变。
2. Skills 是否真的可以指导不同 AI 工具执行工作。
3. 脚本是否真的运行，而不是只有代码。
4. Transfer 和 Resume 是否真的在 Git 仓库中完成过端到端测试。
5. 异常情况下是否保护已有代码。
6. 测试报告是否真实，有无把 NOT RUN 包装成 PASS。

**最终验收原则：以实际行为和测试证据为准，不以 Agent 的自我评价为准。**

v0.1 的最终目标不是让 Agent 生成一套看起来完善的规范，而是建立一套可以长期使用、可以跨电脑接力、可以由不同 AI 工具共同执行的个人研发工作流。