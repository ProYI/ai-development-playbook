# 模板：design.md（技术设计文档）

<!--
使用说明：
1. 复制到 features/[<group>/...]FEATURE-NNN-<slug>/design.md。
2. 【必填】不可留空；【可选】可删除。
3. 字段与 standards/workflow.md 一致；跨仓库接口契约单独放 contracts/。
-->

# FEATURE-NNN 技术设计（示例标题：用户登录技术设计）

## 1. 概述【必填】

- **Feature ID**: FEATURE-001
- **日期**: YYYY-MM-DD
- **状态**: draft / confirmed（用户确认后改为 confirmed）
- **依赖需求**: requirement.md 的版本或确认日期

## 2. 总体方案【必填】

- 方案描述与技术选型（简述为什么这样选）。
- 涉及仓库与各自职责（与 requirement.md §1 的涉及仓库一致）。

## 3. 模块与仓库划分【必填】

| 仓库 | 模块 | 职责 | 对应 Task |
|---|---|---|---|
| backend-user | auth | 登录 API、Token 签发 | TASK-001 |
| frontend-web | login-page | 登录页 UI 与调用 | TASK-002 |

## 4. 跨仓库接口契约【必填（跨仓库 Feature）】

> 详细契约放 contracts/ 目录，本节只列索引。

| 契约文件 | 内容摘要 | 状态 |
|---|---|---|
| contracts/login-api.md | 登录 API 请求/响应/错误码 | confirmed |

## 5. 数据与存储设计【可选】

- 库表设计等；数据库设计细节如仅涉及单仓库，应放该代码仓库内（standards/git-workflow.md 规则 G-12）。

## 6. 错误处理与边界情况【必填】

- 关键失败场景与处理策略。

## 7. 安全与风险【可选】

## 8. 设计决策记录【必填】

> 重要决策也可同时记入 decisions.md；此处记录技术层决策。

| 编号 | 决策 | 原因 | 影响仓库 |
|---|---|---|---|

## 9. 确认记录【必填】

- **确认人**: 用户
- **确认日期**: YYYY-MM-DD
- **确认内容**: 技术方案（含跨仓库接口契约）
