# 从 Git Clone 到首次任务

适用版本：v0.1 公开源码。规范以本公开 Git 版本的 Standards 为准；原已接受规则字节保持，私人维护历史不随公开树提供。不同 AI 宿主 / OS 支持范围见限制说明，不假设存在 `v0.1` tag。

## 1. 获取 Playbook，不与产品仓库混淆

```bash
git clone https://github.com/ProYI/ai-development-playbook.git
cd ai-development-playbook
git rev-parse HEAD
git remote -v
```

这是 Playbook 本体，不是业务 product-docs 仓库。不要复制用户目录、凭据或未提交产品内容。Git 按模式恢复脚本可执行位；完整性应按公开固定 Git archive 视图核验，ZIP 不是全部验证的替代品。公开分发不需要获取旧私人历史 / 容器 / 业务远端。

## 2. 依赖

| 工具 | 要求 / 验证 |
|---|---|
| Bash | 3.2+；`bash --version`。完整既有实测环境另见实施报告，不把最低要求当全部版本实测 |
| Git | 2.x；`git --version`；项目脚本/claim检查当前支持SHA-1仓库 |
| yq | **mikefarah/yq v4**；`yq --version`。不是同名Python工具，不提供自制YAML降级解析器 |
| Python | Python3，供`claim-check.py`使用；正式入口仅标准库，不要求PyYAML |

### Linux x86_64：无sudo的固定依赖安装示例

以下命令下载固定 v4.44.3 到新的私有目录，先核SHA再安装到你选择的前缀。此SHA与已归档官方checksums核对一致；不宣称独立签名认证。其它架构/版本须另取官方对应资产和校验值，不能套此SHA。

```bash
set -e
INSTALL_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/playbook-tools.XXXXXXXX")
mkdir -p "$INSTALL_ROOT/bin"
curl --fail --silent --show-error --location \
  --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 90 \
  -o "$INSTALL_ROOT/yq_linux_amd64" \
  https://github.com/mikefarah/yq/releases/download/v4.44.3/yq_linux_amd64
printf '%s  %s\n' \
  a2c097180dd884a8d50c956ee16a9cec070f30a7947cf4ebf87d5f36213e9ed7 \
  "$INSTALL_ROOT/yq_linux_amd64" | sha256sum -c -
install -m 0755 "$INSTALL_ROOT/yq_linux_amd64" "$INSTALL_ROOT/bin/yq"
export PATH="$INSTALL_ROOT/bin:$PATH"
yq --version
```

这里PATH只作用于当前shell。
安装到长期用户目录时由用户自行选择，并在新shell再核版本。
```bash
YQ_BIN="$HOME/.local/bin/yq"
YQ_TMP=$(mktemp "${TMPDIR:-/tmp}/yq.XXXXXXXX")

curl --fail --silent --show-error --location \
  --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 90 \
  -o "$YQ_TMP" \
  https://github.com/mikefarah/yq/releases/download/v4.44.3/yq_linux_amd64

printf '%s  %s\n' \
a2c097180dd884a8d50c956ee16a9cec070f30a7947cf4ebf87d5f36213e9ed7 \
"$YQ_TMP" | sha256sum -c -

mkdir -p "$HOME/.local/bin"
command install -m 0755 "$YQ_TMP" "$YQ_BIN"
rm -f "$YQ_TMP"
"$YQ_BIN" --version

```
本项目不修改全局Git、shell启动文件或系统Python。下载/校验失败就停止，不自动换镜像或关闭TLS。

macOS可参考`brew install yq`，Windows可参考`scoop install yq`并在Git Bash运行；这些是平台安装说明，不是既有原生macOS/Windows实测。官方来源：[mikefarah/yq](https://github.com/mikefarah/yq)。

## 3. 配置外部产品 Workspace

Playbook库保存规范/模板/工具；产品代码和`product-docs`是各自独立Git库。`workspace.yaml`放在**产品Workspace根**，不是仅放Playbook根再对另一个目录调用脚本。

```bash
PLAYBOOK=$(pwd -P)                         # 当前位于Playbook根
WS="$HOME/work/my-product-workspace"
mkdir -p "$WS"
cp "$PLAYBOOK/workspace.yaml.example" "$WS/workspace.yaml"
# 用编辑器修改 "$WS/workspace.yaml"：真实product名、docs_repo、每库name/url/path。
```

- `docs_repo`必须对应一个`repositories[].name`，各name/path唯一；path相对于`WS`。
- 禁止绝对/越界/重复规范化路径、父子嵌套或经符号链接逃逸。
- URL只写配置，不硬编码脚本，不在URL内写密码/token。
- `defaults.main_branch`是参考字段，**init不会据此切换既有分支**。实际Feature分支必须逐库核实。
- Git认证由用户既有安全credential helper/受保护askpass提供。不得把临时测试`.gitconfig`、本地fixture无认证、或账户能Push等同产品Task执行权。

```bash
"$PLAYBOOK/scripts/init-workspace.sh" "$WS"
"$PLAYBOOK/scripts/workspace-check.sh" "$WS"
"$PLAYBOOK/scripts/workspace-sync.sh" "$WS"
python3 "$PLAYBOOK/scripts/claim-check.py" --help
```

init仅Clone缺失目录，已有Git库不覆盖；check会fetch并写Git对象/FETCH_HEAD，但不改分支/工作文件；sync仅安全fast-forward，dirty/ahead/分叉/未知状态STOP。工具不会创建Feature/Task/Session，不会认领或授予权限。

退出码：init/sync为0成功、1部分失败或停止、2环境/配置错误；check为0正常、1风险、2检查/环境失败。完整规则见[脚本说明](../scripts/README.md)。不要靠自动stash/reset/force“修成绿色”。

## 4. 不触碰业务远端的三仓库演示

下面仅创建**新的本地临时Git夹具**，用真实官方yq修改示例配置。身份明确是fixture，不复用原A/B/C，只有README，没有产品代码/AC/Task/Session。

```bash
# 已完成步骤2，且PLAYBOOK为当前Playbook根绝对路径。
DEMO=$(mktemp -d "${TMPDIR:-/tmp}/playbook-demo.XXXXXXXX")
mkdir -p "$DEMO/seeds" "$DEMO/remotes" "$DEMO/workspace"
for name in product-docs core cli; do
  git init --initial-branch=main "$DEMO/seeds/$name"
  printf 'Isolated Playbook demo: %s\n' "$name" > "$DEMO/seeds/$name/README.md"
  git -C "$DEMO/seeds/$name" add -- README.md
  git -C "$DEMO/seeds/$name" -c user.name='Playbook demo fixture' \
    -c user.email=playbook-demo@test.invalid commit -m 'test: isolated demo fixture'
  git clone --bare "$DEMO/seeds/$name" "$DEMO/remotes/$name.git"
done
cp "$PLAYBOOK/workspace.yaml.example" "$DEMO/workspace/workspace.yaml"
DEMO_DOCS="$DEMO/remotes/product-docs.git" \
DEMO_CORE="$DEMO/remotes/core.git" \
DEMO_CLI="$DEMO/remotes/cli.git" yq -i '
  .product.name = "batch5-demo" |
  .repositories = [
    {"name":"product-docs","url":strenv(DEMO_DOCS),"path":"sample/product-docs"},
    {"name":"core","url":strenv(DEMO_CORE),"path":"sample/core"},
    {"name":"cli","url":strenv(DEMO_CLI),"path":"sample/cli"}
  ]' "$DEMO/workspace/workspace.yaml"
"$PLAYBOOK/scripts/init-workspace.sh" "$DEMO/workspace"
"$PLAYBOOK/scripts/init-workspace.sh" "$DEMO/workspace"  # 幂等，跳过已有库
"$PLAYBOOK/scripts/workspace-check.sh" "$DEMO/workspace"
"$PLAYBOOK/scripts/workspace-sync.sh" "$DEMO/workspace"
```

预期：三库Clone成功，重复init跳过，check正常，sync无需同步。保留演示目录用于排查；清理只针对你刚创建的DEMO，绝不清真实Workspace。

## 5. 调用工具无关 Skill，而非自动生命周期CLI

没有通用的`playbook start/transfer`命令，也不保证任意宿主AI工具自动发现SKILL.md。把下列提示交给具有相应本地读写权限的AI，并替换真实路径；由AI完整读取Skill与其指向的权威规范/模板，不维护另一个状态机。

**首次规划（需要用户真实需求，输出待审批方案）：**

> 请完整读取`<PLAYBOOK>/skills/feature-planning/SKILL.md`及其要求的Standards/Templates，读取`<WS>/workspace.yaml`与product-docs必要上下文。需求为`<明确背景/范围/验收目标>`。仅产出待用户审批方案；不要未经确认标Task READY、认领、实现、Commit或Push。编号先查重，不读全量历史聊天。

**开始一个已批准Task（权限必须由完整专属前置取得）：**

> 请按`<PLAYBOOK>/skills/session-start/SKILL.md`读取`<WS>`、`<FEATURE>/<TASK>`及真实新执行环境。先只读核路径、版本、状态、依赖、原Owner与Session身份；任务不存在/未批准、dirty、远端未知或旧Session ACTIVE等任一情况STOP，Owner和Session文件不得变化。候选ID先查重；只有精确写集/操作授权、普通Push/fresh确认及完整T-17/路径门槛后才能开工。不复用旧身份、不reset/force。

其它入口：[8个Skill索引](../skills/README.md)。TRANSFERRED只能新Session Resume；CLOSED未完成Task只能合法normal-reclaim；DONE不能重新认领。Review PASS不是DONE，Close不是Transfer或代码备份。

机械入口`claim-check.py`始终`write_permission=false`：PASS只提供部分Git/字段证据，不能代替Skill或授权。三模式与实际参数见[脚本说明](../scripts/README.md)及`session-start`§3c。不要凭空填真实Session/C/父SHA来“试成功”。本地演示没有批准Task；按session-start读取输入后应STOP，不创建Session/Owner。

## 6. 下一步与验收证据

- 生产使用前确认业务仓库、branch与操作授权；演示成功不扩大到业务写权限。
- [限制与安全恢复](finalization/LIMITATIONS-AND-RECOVERY.md)。
- [公开分发与完整性说明](PUBLICATION.md)：只核公开 Git 固定版本，不要求获取私人历史或原始执行载荷。
- [实施报告](implementation-report.md)、[公开交付边界](PUBLICATION.md)。最终人工验收与项目Push/tag独立批准。
