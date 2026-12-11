---
name: mihomo-headless-setup
description: This skill should be used when a user provides a Debian/Ubuntu .deb package (for example Clash Verge Rev) plus a Clash/Mihomo YAML configuration and asks to install the package and configure headless, terminal-only proxy usage. It handles deb installation, config migration, rule data, shell helper scripts, verification, and troubleshooting without requiring a GUI.
---

# Mihomo 无界面代理一键配置

## Overview

把一个 `.deb` 安装包和一份 Clash/Mihomo `config.yaml` 变成一套可直接在终端使用的代理环境：安装软件包、把配置放到固定目录、准备规则数据、安装 `proxy` 命令、接入 shell 启动文件，并做端到端验证。整套流程不需要桌面环境，也不启用 TUN。

## When to use this skill

在出现以下任一情况时启用：

- 用户给出 `.deb` 包和 YAML 配置，要求“从头配置 / 一键配置 / 装好并配好”
- 用户要求在没有 GUI 的机器上用 Clash Verge / Mihomo
- 用户要求把代理配置、启停脚本、节点切换做成可直接敲命令的形式

## Required inputs

- 一个有效的 Debian `.deb` 包路径（通常是 `Clash.Verge_*_amd64.deb`）
- **一份由用户自备的 Clash/Mihomo 格式 `config.yaml`**；本技能与仓库不含任何 YAML 配置，也不会下载订阅
- 目标机器为 Debian/Ubuntu 系，且具备 `sudo` 权限
- 已验证的安装包来源：Clash Verge Rev v2.5.10 release，<https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>

## Workflow

### Step 1: 确认输入

确认 deb 包与配置文件存在，并用 `dpkg-deb -f <deb> Package` 读取包名。不要打印配置文件内容——其中通常包含节点地址、UUID 等敏感信息。

### Step 2: 运行安装脚本

执行：

```bash
bash <skill目录>/scripts/setup_mihomo.sh <deb路径> <config.yaml路径>
```

脚本会：

1. 校验 deb 架构、读取包名
2. 用 `apt install -y` 安装（已安装则跳过）
3. 备份并复制配置到 `$HOME/.config/mihomo/config.yaml`，权限设为 600
4. 从已安装资源目录复制 `geosite.dat / geoip.dat / Country.mmdb / ASN.mmdb`
5. 安装 `$HOME/.config/mihomo/proxy.sh` 与 `$HOME/.local/bin/proxy`
6. 在 `$HOME/.bashrc` 中幂等写入加载行
7. 用 `verge-mihomo -t -d ... -f ...` 校验配置

默认复制配置；加 `--move-config` 可改为移动。需要自定义目录时设置 `MIHOMO_HOME`、`BIN_DIR`、`BASHRC`、`MIHOMO_BIN`。

### Step 3: 处理 sudo 交互失败

当前若不是交互终端、`sudo` 需要密码且无免密权限，脚本会退出码 2 并打印手动安装命令。此时：

1. 明确告诉用户在普通终端执行 `sudo apt install -y <deb路径>`
2. 用户完成后，用 `--no-install` 重跑脚本
3. 不要尝试用提取 deb、用户级解压等方式绕过系统安装

### Step 4: 验证

安装脚本末尾会做配置校验。另外在新交互式 shell 中验证：

```bash
type -t proxy
proxy on
proxy node
proxy test
proxy off
```

`proxy node` 应显示当前节点、选择组与模式；`proxy test` 应返回 HTTP 状态码。若配置校验因规则数据缺失失败，优先补齐 geodata 文件，不要联网下载时长时间阻塞。

### Step 5: 汇报结果

报告安装路径、可用命令、当前模式（通常是 `rule`）、TUN 状态（默认关闭）、代理端口（HTTP 7890 / SOCKS 7891 / 控制接口 9091），以及如何开关代理。

## Resources

- `scripts/setup_mihomo.sh` — 端到端安装配置脚本，接受 deb 路径、配置路径和选项
- `assets/proxy.sh` — 已调试好的代理助手，实现 `proxy on/off/status/node/nodes/use/delay/ip/conns/test`
- `assets/proxy` — PATH 中的可执行薄封装，供非交互式场景使用
- `references/commands.md` — 命令表、文件布局、控制接口与排障说明；遇到节点切换、选择组变化、geodata 缺失等问题时读取
- `AGENTS.md` / `CLAUDE.md` — 面向非 CodeBuddy 编码 agent 的通用入口说明

## Constraints

- 不得在回复中输出配置里的节点名、UUID、密钥等敏感内容。
- 默认启用规则模式而非全局模式；默认关闭 TUN，不接管系统全局流量。
- 助手脚本只影响当前 shell 的环境变量与当前用户的 `verge-mihomo` 进程。
- 配置文件是静态快照，不会自动更新订阅；节点集体失效时提示用户更新配置并重跑 `proxy restart`。
