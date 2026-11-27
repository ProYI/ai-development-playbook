# AI Development Playbook

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

用 **Git + Markdown/YAML + Bash** 组织 AI 辅助研发：把需求、任务、执行会话、独立审查和交接恢复做成可读、可追溯的协作流程。

**v0.1 · 中文 · 工具无关。** Batch5 的既有限定范围交付已由维护者确认；这不扩大未测平台、真实生产网络或所有 AI 宿主的支持范围。GitHub 发布与交付验收是两个独立事项，发布状态见 [发布与隐私说明](docs/PUBLICATION.md)。

## 适合谁

- 希望多个 AI 会话 / 人工开发者顺序接力，而不依赖聊天记忆的项目。
- 产品文档、后端、前端等分布在独立 Git 仓库的工作区。
- 需要明确授权、所有权、独立 Review、停止条件和恢复证据的研发协作。

**不是**自动编程平台、通用生命周期 CLI、生产分布式锁或凭据管理器。工具检查成功不等于取得业务写权限；本项目不自动创建任务、认领会话或发布产品代码。

## 快速开始

```bash
git clone https://github.com/ProYI/ai-development-playbook.git
cd ai-development-playbook
```

依赖：Git 2.x、Bash 3.2+、**mikefarah/yq v4**；只读 claim 检查另需 Python 3（标准库）。最低版本要求不代表所有组合均已实测。详见 [完整上手指南](docs/getting-started.md)。

在产品的独立 Workspace 中配置仓库，**不要把业务配置、凭据或产品代码放进 Playbook 仓库**：

```bash
PLAYBOOK=$(pwd -P)
WS="$HOME/work/my-product-workspace"
mkdir -p "$WS"
cp "$PLAYBOOK/workspace.yaml.example" "$WS/workspace.yaml"
# 先编辑 workspace.yaml：替换示例产品名、仓库 URL 和相对路径。
"$PLAYBOOK/scripts/init-workspace.sh" "$WS"
"$PLAYBOOK/scripts/workspace-check.sh" "$WS"
"$PLAYBOOK/scripts/workspace-sync.sh" "$WS"
python3 "$PLAYBOOK/scripts/claim-check.py" --help
```

这些命令会访问配置中的仓库。第一次使用建议先运行 [不触碰业务远端的三仓库演示](docs/getting-started.md#4-不触碰业务远端的三仓库演示)。配置不正确、状态未知或存在竞争时应停止，不自动 stash/reset/rebase/force。

## 如何使用协作流程

1. 阅读 [Standards](standards/README.md)，它是状态、权限与停止条件的唯一权威来源。
2. 用 [Templates](templates/README.md) 描述需求、设计、任务、交接与交付；规划先审批，再执行。
3. 按 [Skills](skills/README.md) 把工具无关指令交给有相应文件权限的 AI。不同宿主的安装 / 自动发现方式需自行确认。
4. Task 开始前完成专属前置与授权；按任务执行、Checkpoint、独立 Review、Close 或 Transfer 的规则推进。
5. 接续时从真实文件、Git 状态和批准记录恢复，不靠旧聊天猜测、不复用已关闭身份。

核心边界：Review PASS 不自动 DONE；TRANSFERRED 不复活旧会话；CLOSED 未完成任务只走合法 normal-reclaim；Close 不等于 Transfer 或代码备份。只读 `claim-check.py` 始终 `write_permission=false`，不能代替完整 Skill 前置。

## 仓库结构

| 路径 | 内容 |
|---|---|
| `standards/` | 协作、生命周期、任务、Git、工作区与异常规则 |
| `templates/` | 产品文档、交接与交付模板 |
| `skills/` | 8 个工具无关的执行入口 |
| `scripts/` | Workspace 初始化 / 检查 / 同步与只读 claim 检查 |
| `scripts/tests/` | 使用临时本地 Git 夹具的隔离回归 |
| `workspace.yaml.example` | 不含真实业务地址的配置示例 |
| `docs/` | 使用说明、设计背景、术语、限制与发布说明 |
| `IMPLEMENTATION-AND-ACCEPTANCE.md` | 项目实施目标与验收基线 |

公开树采用新的净化 Git 根历史，不包含私人维护提交或原始执行证据；这些材料只在维护者私下副本保留。后续贡献仍须检查可达 Git 历史，不能把删除当前文件或 `.gitignore` 当成脱敏。

## 测试与兼容性

```bash
bash scripts/tests/run-tests.sh
```

依赖 yq v4。测试自建临时 bare 仓库，不应触碰业务远端；参数与隔离边界见 [测试说明](scripts/tests/README.md)。仓库有 89 项既有基础回归用例；新增 GitHub Actions 仅为 Linux 本地夹具回归，不表示已经在 GitHub 运行成功，也不证明生产 HTTPS、物理双机或任意 AI 宿主适配。

主要已有验证环境为 Windows Git Bash / WSL2；原生 macOS、其它环境组合及真实生产认证需另行验证。数据安全与恢复边界见 [限制说明](docs/finalization/LIMITATIONS-AND-RECOVERY.md)。

## 贡献、支持与安全

- [贡献指南](CONTRIBUTING.md)：最小改动、隔离测试、规则一致性和隐私检查。
- [问题与支持](SUPPORT.md)：先搜索已有 Issue，提交最小、脱敏的复现。
- [安全政策](SECURITY.md)：不要在公开 Issue / PR 上传凭据或敏感证据。
- [社区行为准则](CODE_OF_CONDUCT.md)。

业务执行日志、用户目录、内部地址、令牌和真实 Workspace 配置不是贡献材料。发现已公开凭据时应立即撤销 / 轮换；只删除文件或提交不能补救泄露。

## 许可证

自有代码与文档采用 [MIT License](LICENSE)，版权归 ProYI。外部依赖与引用各自遵循原许可证，不因本项目许可证而重新许可。项目按现状提供，不提供商业支持或生产安全保证。
