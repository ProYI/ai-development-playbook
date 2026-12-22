---
name: feature-planning
description: 将一个 Feature 从需求整理推进到可执行任务规划——明确范围与验收标准、判断复杂度、识别涉及仓库、形成技术设计与跨仓库接口契约、拆分 Feature→Task→Subtask、识别依赖/并行/风险，产出待用户审批的方案。工具无关。
---

# Skill: feature-planning

## 1. 触发条件

**使用本 Skill 当**：
- 用户提出一个新的产品需求或工程改造，需要立项为一个 Feature。
- 用户要求对已有 Feature 重新规划（范围变更、Task 重组）。

**不使用本 Skill 当**：
- 已有确认的 Task 等待执行 → 用 `task-execution`。
- 只是单文件小修改且用户已明确方案 → 按 S 级流程直接执行，仍需登记 delivery，但不必走完整规划。
- 需要跨电脑移交正在进行的 Task → 用 `session-transfer`。

**是否需要用户发起**：是。Feature 立项与方案审批必须由用户发起并确认（`standards/exception.md` 规则 E-01：不得擅自扩大需求范围）。

**前置状态**：无前置 Skill；但 Feature 目录尚未创建时，本 Skill 负责创建。

## 2. 输入与上下文

**必须读取**：
- 产品级上下文：`product-docs` 中已有的相关需求 / 架构 / 现有 Feature 清单（定位 FEATURE-NNN 编号，递增）。
- 本次需求素材：用户提供的描述、截图、参考文档等。
- `standards/workflow.md` §4（S/M/L 判定）、`standards/task-management.md`（Task 字段与状态机）、`docs/glossary.md`（ID 格式）。
- `templates/requirement.md`、`templates/design.md`、`templates/task.md`。

**按需读取**（仅当相关）：
- `contracts/` 已有接口契约（避免重复定义）。
- 涉及仓库的现有代码结构（确认模块归属）。
- `workspace.yaml`（确认仓库名与路径，Task 的 Repository 字段须与之一致）。

**需要用户提供**：
- 需求背景与目标。
- 验收标准（如用户未明确，本 Skill 起草后必须请用户确认）。
- 范围外内容（防止范围蔓延）。

**不需要**：扫描全部 Git 历史、读取所有 Session 记录。

## 3. 执行步骤

1. **确定 Feature ID 与目录路径**：在 `product-docs/features/` 下递归查找全部已有 `FEATURE-NNN-*` 目录的最大编号，分配全产品唯一的 `FEATURE-NNN`，结合需求主题/阶段分组与可读短名确定 `<feature-dir>` = `features/[<group>/...]FEATURE-NNN-<slug>/`（`<slug>` 必填，例如 `features/billing/s3/FEATURE-001-closeout/`），创建目录结构（requirement.md / design.md / decisions.md / issues.md / progress.md / handoff.md / contracts/ / tasks/ / sessions/ / delivery.md，按 Baseline §11）。
   - **多阶段大需求统一收口**：若为从头规划的多阶段需求，其跨阶段总计划/总设计（`plan.md`、`design.md`、`adr/`）直接放在主题分组目录 `features/<topic>/` 下，各阶段子需求分别放在 `features/<topic>/<stage>/FEATURE-NNN-<slug>/`；注意 `tasks/`、`sessions/`、`reviews/`、`contracts/` 仅允许位于 `FEATURE-NNN-<slug>/` 内，不得用作外层分组目录名。
2. **整理需求**：按 `templates/requirement.md` 起草 requirement.md——明确范围内、范围外、验收标准（AC-N，可验证）、涉及仓库、复杂度建议（S/M/L）。复杂度由任务性质决定，不由工具决定（`workflow.md` 规则 W-05：跨仓库至少 M 级）。
3. **判断复杂度并裁剪流程**：按 `workflow.md` §4 判定 S/M/L，记录判定理由；L 级强制 Approval 阶段，M/S 可合并确认但须留 decisions 记录（规则 W-01）。
4. **识别涉及仓库**：列出 Task 将涉及的代码仓库名（与 `workspace.yaml` 一致）；跨仓库内容放 product-docs，仓库内部细节留各代码仓库（`git-workflow.md` 规则 G-12）。
5. **技术设计**：按 `templates/design.md` 起草 design.md——总体方案、模块与仓库划分、错误处理。跨仓库 Feature 必须在 `contracts/` 定义接口契约（请求/响应/错误码），先于实现（规则 G-11：契约变更先提交 product-docs）。
6. **拆分 Task 与 Subtask**：
   - 每个 Task 有清晰交付边界与所属 Repository（`task-management.md` 规则 T-01：跨仓库工作拆分为每仓库一个 Task 或用 Subtask 区分）。
   - 不过度拆分（规则：Task 是可独立交付的工作包，Subtask 是 Session 执行单元）。
   - 每个 Task 文件按 `templates/task.md` 起草：Status=TODO、Repository、Depends On、完成条件、测试状态（初始 NOT RUN）。
7. **识别依赖、并行与风险**：
   - 依赖无环（规则 T-13），只允许同 Feature 内依赖。
   - 并行 Task 考虑文件/接口/仓库依赖（`collaboration.md` 规则 C-03/C-04：不同模块可并行，公共接口先约定）。
   - 风险记录到 design.md 或 issues.md。
8. **记录决策**：重要技术/范围决策写入 decisions.md（含依据）。
9. **输出待审批内容**：向用户呈现 requirement.md（范围+AC）、design.md（方案+契约）、Task 清单（依赖图），请求确认。

## 4. 输出要求

**落盘文件**（product-docs 仓库 Feature 目录）：
- `requirement.md`（含 AC-N，待用户确认）
- `design.md` + `contracts/*`（跨仓库时）
- `tasks/TASK-NNN.md`（每个 Task 一份，Status=TODO）
- `decisions.md`（决策记录）
- `issues.md`（如识别到问题）
- `progress.md`（记录立项事件）

**不落盘**：代码修改（本 Skill 不改代码）。

**汇报**：向用户输出 Feature ID、复杂度、Task 清单与依赖图、待确认事项清单。

## 5. 异常处理

| 异常 | 处理 |
|---|---|
| 需求不明确 / 验收标准无法量化 | 停止拆分，列出待澄清问题请用户回答（requirement.md §6） |
| 发现方案影响已确认架构或公共接口 | 记录 Issue + Decision，请求用户审批（规则 E-02），不得先斩后奏 |
| 依赖形成环 | 视为规划缺陷，回到步骤 6 重新拆分（规则 T-13） |
| 跨仓库接口与已有契约冲突 | 不擅自改契约，记录冲突请用户裁决 |
| 涉及仓库在 workspace.yaml 不存在 | 报告缺失仓库，请用户确认 workspace 配置 |

## 6. 完成条件

全部满足：
1. requirement.md / design.md / contracts / tasks 文件已按模板创建并落盘。
2. 每个 Task 有 Repository、Depends On、完成条件、初始测试状态。
3. 依赖无环、并行关系已标注。
4. 复杂度已判定并记录。
5. **用户已确认需求范围、验收标准与技术方案**（decisions.md 有确认记录）。
6. Task 状态为 TODO（等用户指派或 session-start 认领后转 READY）。

不因“文件写完”就视为完成——用户确认是硬条件。

## 7. 禁止行为

- 不得擅自扩大需求范围或修改验收标准（规则 E-01）。
- 不得未经用户确认就把有重大架构影响的方案当成最终方案。
- 不得为了拆任务而过度拆分。
- 不得将 Task 标记为 DONE 或 PASS（本 Skill 不执行代码）。
- 不得擅自修改已确认的接口契约。
- 不得覆盖用户已有的 Feature 文档——发现冲突先报告。
- 不得隐瞒识别到的风险或问题（规则 E-03）。

## 8. 与其他 Skill 的关系

- 规划完成后，Task 通过 `session-start` 认领、`task-execution` 执行。
- 规划阶段发现的紧急问题可触发 Hotfix（`exception.md` 规则 E-05），独立于本 Feature。
