# 贡献指南

感谢帮助改进 AI Development Playbook。欢迎文档纠错、清晰的缺陷复现和有范围的功能建议。提交前请阅读 [行为准则](CODE_OF_CONDUCT.md) 与 [安全政策](SECURITY.md)。

## 基本原则

- Standards 是唯一规则源。修改协议需说明受影响的模板 / Skill / 脚本，不并存第二套状态机。
- 先描述问题、预期行为、范围和验收目标；大改动先开 Issue 讨论，不默认扩大需求。
- 小型、可审查的 PR 优先。不在维护中顺手重构、不修改历史证据来把失败变成通过。
- 只提交有权贡献的内容；贡献适用仓库 MIT 许可证。不要复制来源 / 许可证未知的代码。

## 本地验证

```bash
git clone https://github.com/ProYI/ai-development-playbook.git
cd ai-development-playbook
# 安装 Bash、Git、mikefarah/yq v4；Python 3 用于 claim 检查。
bash -n scripts/*.sh scripts/tests/run-tests.sh
python3 scripts/claim-check.py --help
bash scripts/tests/run-tests.sh
git diff --check
```

测试使用新临时 Git 夹具。不要用真实业务 Workspace、凭据、旧 Session 或原机身份来测试 PR。详细测试范围见 [测试说明](scripts/tests/README.md)。说明实际执行的系统、工具版本、命令及 PASS / FAIL / NOT RUN，不把静态检查或 CI 当完整生命周期验证。

## 隐私与 Git 身份

- 使用 GitHub 提供的 noreply 邮箱（GitHub Settings → Emails），只对当前仓库设置 Git 身份；不要在 PR 贴真实邮箱或全量 `git config`。
- 配置示例使用占位地址；提交最小脱敏复现，不上传 `.env`、密钥、令牌、内部 URL、用户目录或原始执行包。
- 检查暂存文件和历史；`.gitignore` 不会删除已跟踪内容或旧提交。推荐使用 Gitleaks 并私下复核告警，原报告可能含敏感信息。
- 不要在文档、Actions、Issue 或 PR 中输出 `Authorization`、askpass 输出或未经脱敏的环境变量。

PR 请包含问题 / 改动范围 / 验证命令 / 未测限制，以及是否改变规则或外部依赖。维护者审查通过后再合并；批准一个 PR 不授予任何业务产品的执行权限。
