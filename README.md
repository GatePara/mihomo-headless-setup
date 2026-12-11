# mihomo-headless-setup

一套可移植的终端代理配置工具：给一个 `.deb` 安装包和一份用户自备的 YAML 配置，自动把 Clash Verge Rev / Mihomo 配成纯终端可用的代理环境。CodeBuddy 可以把它当 skill 自动加载；其他 AI 可通过 `AGENTS.md` / `CLAUDE.md` 或直接调用脚本使用。

## 重要：YAML 配置请自备

**本仓库不包含任何 `config.yaml`，也不会下载订阅。**

使用时必须自己准备 Clash/Mihomo 格式的配置文件，并把路径传给安装脚本：

```bash
bash scripts/setup_mihomo.sh <deb路径> <你自己的config.yaml路径>
```

配置文件通常包含节点地址、UUID 等敏感信息，请勿提交到仓库。

## 安装包来源

已验证的安装包来自 Clash Verge Rev v2.5.10：

<https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>

也可以使用其他兼容 Mihomo 核心的 Debian 包；若核心二进制不叫 `verge-mihomo`，用 `MIHOMO_BIN` 环境变量指定。

## 功能

- 安装 deb 包（或 `--no-install` 跳过）
- 把用户自备的配置复制到 `~/.config/mihomo/config.yaml`，权限 600
- 复制规则数据 `geosite.dat / geoip.dat / Country.mmdb / ASN.mmdb`
- 安装 `proxy` 命令并接入 `~/.bashrc`
- `proxy on` / `proxy off` 自动设置和还原终端与 git 的代理
- 支持查看当前节点、切换节点、测延迟、查看出口 IP 和活动连接

详见 `SKILL.md` 和 `references/commands.md`。

## 在不同 AI 中使用

### CodeBuddy

把这个目录放到 `~/.codebuddy/skills/mihomo-headless-setup/` 即可。之后给 CodeBuddy 一个 deb 包和你的 YAML 配置，说“从头配置”就会触发。

### Codex CLI / Cursor / Cline / Aider 等

仓库根目录的 `AGENTS.md` 会被多数编码 agent 自动读取。把仓库放到项目里，或直接告诉 agent 仓库路径，它就能按里面的流程执行。

### Claude Code

读取 `CLAUDE.md`（完整流程指向 `AGENTS.md`）。

### 其他 AI

只要能执行 shell，直接让它运行：

```bash
bash <仓库路径>/scripts/setup_mihomo.sh <deb路径> <config.yaml路径>
```

或者在提示词里写明：“阅读这个仓库的 `README.md`、`AGENTS.md` 和 `scripts/setup_mihomo.sh`，按里面的流程配置。”

安装完成后的 `proxy` 命令与 AI 无关，任何终端都能直接用。
