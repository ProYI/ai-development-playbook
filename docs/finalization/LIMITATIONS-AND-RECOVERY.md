# v0.1 已知限制与安全恢复

权威定义在 Standards；本文只作用户导航，不新增状态、例外或权限，不替代完整 Skill 前置。

## 支持与验证边界

- 基础脚本已有 Git Bash / WSL 的限定本地验证，仓库提供 89 项新临时本地 Git 夹具回归；最低版本不是所有系统 / 组合已测保证。
- `claim-check.py` 使用 Python 3 标准库、支持当前格式与 SHA-1 仓库。它不是权限服务、并发锁、自动 Skill 引擎或多仓库事务。
- Skill 是工具无关 Markdown 指令。安装、发现、真实文件权限与不同宿主 / OS 的适配由使用者另验。
- 私下原机未测 / 单项豁免保持原状态。公开代码或本地夹具不等于原机、物理双机、生产 HTTPS 故障或完整独立 AI 生命周期验证。
- 公开 Git 的 fresh 包含 / 最新状态 / 独立副本可见，应分别核验；不把本地关闭或 Push rc0 当全部证据。

## 遇到风险时

| 现场 | 处理 |
|---|---|
| 路径冲突、非 Git 目录、越界或符号链接风险 | 停止，保留文件 / 目录 / 链接；不自动删除重建 |
| dirty、未知暂存或用户未提交内容 | 核实际 status / diff / 归属，等明确授权；不 add-A / commit-a / stash / reset 吞入数据 |
| ahead、分叉、错分支、detached、无 upstream | STOP；核完整 SHA、分支和操作授权，不自动 rebase / merge / force |
| fetch 失败、未知远端或历史异常 | 保留 UNKNOWN / STOP，不拿旧 tracking ref 冒充 fresh，不关 TLS / 盲重试 / 猜远端 |
| 认领竞争或陈旧 Owner | 普通 Push / fresh 与完整 T-17 / Start / Resume 前置；失败者不执行 |
| 本地 Close 而远端仍 ACTIVE | 不允许接管；只按原精确授权核唯一对象做 persist-only，不复活 Session 或重复 Close / Checkpoint |
| Push 结果拒绝 / 未知 | 分列本地 / Commit / 远端 / 独立副本事实，不造第二对象或推无关 HEAD |
| Transfer 部分保存 | 保留真实事实与 PREPARING，按完整前置和授权补步骤，不假造 B / SELF |
| 审计候选零 / 多 / 错 SHA / 不一致 | 按规范拒绝，不选“最近 HEAD”或隐式作废 |
| 原机未提交代码已丢失 | Close 不保存代码；如实记丢失 / NOT RUN，用户决定重做范围，不复制旧身份 |

## 凭据与清理

业务仓库认证使用批准的 helper / 受保护 askpass，不写 URL、argv、源码、日志或聊天。只清理本轮明确创建的临时资源，不删除真实 Workspace、原机数据或用户未提交文件。不恢复旧产品身份、Session、容器或认证中继来运行公开演示。

私人历史 / 原始证据不随公开 Git 分发。个别旧路径只是 [历史 provenance](../HISTORICAL-REFERENCES.md)，不是公开运行依赖或恢复授权。发现暴露凭据先撤销 / 轮换，见 [安全政策](../../SECURITY.md)。
