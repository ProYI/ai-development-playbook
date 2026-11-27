# v0.1 公开实施与验证范围

## 已交付能力

- Standards：协作、工作流、任务、会话、Git、交接、异常和多仓库 Workspace 的唯一权威规则。
- Templates：需求 / 设计、交接与交付的文档格式；不独立创建状态机。
- 8 个 Markdown Skill：规划、Start、任务执行、Checkpoint、独立 Review、Close、Transfer、Resume；工具无关，不承诺宿主自动发现。
- 3 个 Workspace 脚本与只读 claim 检查；不自动授权、创建产品 Task / Session 或执行生命周期写入。
- 89 项新临时本地 Git 夹具基础回归，README / 上手 / 限制 / 贡献 / 安全政策与 CI。

维护者已确认既有限定交付范围。本公开树不改正式源码、规则、模板、Skill、设计或原实施 / 验收基线；私人审核材料和原始执行证据不随公开仓库分发。

## 可复现的检查

```bash
bash -n scripts/*.sh scripts/tests/run-tests.sh
python3 scripts/claim-check.py --help
bash scripts/tests/run-tests.sh
```

依赖与隔离方式见 [上手指南](getting-started.md)、[测试说明](../scripts/tests/README.md)。静态检查、机械 PASS、原始日志完整性、真实业务执行与最终人工验收必须分列，不能互相冒充。

## 不扩大的范围

私下既有验收保留其限定范围和单项豁免 / NOT RUN。公开新根历史不伪造原机、独立 AI、产品 HTTPS 或故障现场，也不把未随仓库披露的证据当公开可下载材料。生产权限 / 数据安全、不同系统、物理双机与 AI 宿主适配需按具体场景另验。

GitHub Actions 配置是将来的 Linux 隔离回归入口；本报告不凭文件存在宣称 CI 运行成功。不自动创建 tag、release 或业务 Session。
