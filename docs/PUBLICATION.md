# 公开分发与隐私边界

## 当前公开树

维护者已确认 v0.1 / Batch5 的既有限定交付范围，并明确批准重建不含私人历史和原始执行证据的公开 Git 快照。目的仓库为：

https://github.com/ProYI/ai-development-playbook.git

公开分支使用新的 Git 根提交和 GitHub noreply 作者身份；不导入本地私人维护历史、原始审核 / 执行包、业务配置、内部地址、用户目录或凭据。完整私下维护历史另行保留，不因公开发布而重写、披露或变成公开依赖。

## 完整性与复现

`docs/PUBLIC-SNAPSHOT.sha256` 绑定本公开源树的文件原字节（不含清单自身）。不要把 checkout 的换行转换当 Git 原字节；在有完整公开 Git 对象的仓库根，对清单所属版本执行：

```bash
set -e
VIEW=$(mktemp -d "${TMPDIR:-/tmp}/playbook-public-view.XXXXXXXX")
VIEW_COMMIT=$(git log -1 --format=%H -- docs/PUBLIC-SNAPSHOT.sha256)
git archive "$VIEW_COMMIT" | tar -xf - -C "$VIEW"
(cd "$VIEW" && sha256sum -c docs/PUBLIC-SNAPSHOT.sha256)
```

文件以后改变时应在原固定版本回读，而非追改旧清单。脚本按 Git 模式恢复可执行位；ZIP、文件哈希、SSH 身份成功或 Push rc0 均不单独证明全部发布 / 业务验收通过。

## 发布验证与测试边界

真实发布以目的分支的 fresh ref / 对象包含，以及另一新 HTTPS 副本的同版本回读为准。私下保存的发布回执不随源码带出私人数据；不在文档中循环写入承载自身的 commit SHA。

公开树附带可自行复现的本地隔离基础回归。源码发布、仓库中存在 CI 文件、或静态 / 哈希检查，不表示 GitHub Actions 已执行，更不表示生产 HTTPS、原机、物理双机或任意 AI 宿主的完整流程已验证。无自动 tag / release 或产品 Session 操作。

## 隐私检查

发布前检查候选所有文件、可达 Git 历史和 author / committer 元数据；使用 Gitleaks 及人工 / 私人信息模式复核。没有检出凭据不是绝对安全证明。`.gitignore` 不会抹掉已跟踪内容或历史；不要把 private 维护分支、原始扫描报告或真实 Workspace 推送到公开远端。

发现泄露按 [安全政策](../SECURITY.md) 先撤销 / 轮换，不在公开 Issue 传播原值。
