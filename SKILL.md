---
name: mihomo-headless-setup
description: This skill should be used when a user provides an installer package for a mihomo-compatible client (deb, rpm, Arch package, dmg, zip, AppImage, or tarball) plus a configuration source - preferably a subscription URL, otherwise a Clash/Mihomo YAML file - and asks to set up headless, terminal-only proxy usage on Linux or macOS. It handles cross-platform installation, subscription import, config migration, rule data, shell helper scripts, verification, and beginner-friendly guidance without requiring a GUI.
---

# Mihomo 无界面代理一键配置

## Overview

把一个 mihomo 兼容客户端安装包（`.deb/.rpm/.pkg.tar.*/.dmg/.zip/.AppImage/.tar.*`）和一份配置源（优先订阅链接，其次 YAML）变成一套可直接在终端使用的代理环境：安装软件包、导入配置、准备规则数据、安装 `proxy` 命令、接入 shell 启动文件，并做端到端验证。整套流程不需要桌面环境，也不启用 TUN。

## When to use this skill

在出现以下任一情况时启用：

- 用户给出安装包和订阅链接/YAML，要求“从头配置 / 一键配置 / 装好并配好”
- 用户使用非 Debian 系系统（Fedora、Arch、macOS 等）或已手动安装应用，只需配置终端代理
- 用户要求在没有 GUI 的机器上用 Clash Verge / Mihomo
- 用户要求把代理配置、启停脚本、节点切换做成可直接敲命令的形式

## Required inputs

- 一个可安装的客户端包路径：`.deb / .rpm / .pkg.tar.* / .dmg / .zip / .AppImage / .tar.*`，或已安装的应用（用 `none` + `--no-install`）
- **配置来源由用户提供**：优先订阅链接（`http(s)://`，支持明文/base64/gzip），其次才是本地 Clash/Mihomo `config.yaml`；不传配置时使用已保存的 `subscription.url`
- 目标机器为 Debian/Ubuntu 系，且具备 `sudo` 权限
- 已验证的安装包来源：Clash Verge Rev v2.5.10 release，<https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>

## Workflow

### Step 1: 确认输入

确认操作系统和安装包类型；配置来源优先判断是否为订阅链接（`http(s)://` / `file://`），否则检查本地 YAML 路径，若未传则查找 `~/.config/mihomo/subscription.url`。不要打印订阅链接或配置文件内容——其中可能包含 token、节点地址和 UUID 等敏感信息。面向新用户时先读 `README.md` 的快速开始部分，用最简单的话引导。

### Step 2: 运行安装脚本

执行：

```bash
# 优先使用订阅链接
bash <skill目录>/scripts/setup_mihomo.sh <安装包路径> <订阅链接>

# 已保存订阅链接时可省略配置参数
bash <skill目录>/scripts/setup_mihomo.sh <安装包路径>

# 回退：手动 YAML
bash <skill目录>/scripts/setup_mihomo.sh <安装包路径> <config.yaml路径>
```

脚本会：

1. 检测平台与安装包类型，选择 `apt / dnf / yum / zypper / pacman / hdiutil / unzip` 等安装方式
2. 自动探测 mihomo 兼容核心（`verge-mihomo / mihomo / clash-meta / clash`），支持 `MIHOMO_BIN` 覆盖
3. 导入订阅或本地 YAML，备份旧配置，写入 `$HOME/.config/mihomo/config.yaml`（权限 600）
4. 从系统或应用资源目录复制 `geosite.dat / geoip.dat / Country.mmdb / ASN.mmdb`
5. 安装 `$HOME/.config/mihomo/proxy.sh` 与 `$HOME/.local/bin/proxy`
6. 在 shell 启动文件中幂等写入加载行
7. 用探测到的核心执行 `-t -d ... -f ...` 校验配置

默认复制配置；加 `--move-config` 可改为移动。需要自定义目录时设置 `MIHOMO_HOME`、`BIN_DIR`、`BASHRC`、`MIHOMO_BIN`。

### Step 3: 处理 sudo 交互失败

当前若不是交互终端、`sudo` 需要密码且无免密权限，脚本会退出码 2 并打印手动安装命令。此时：

1. 脚本会按平台和包类型打印对应命令（如 `sudo apt install -y xxx.deb`、`sudo dnf install -y xxx.rpm`、`sudo pacman -U xxx.pkg.tar.zst`）
2. 让用户复制该命令到普通终端执行，然后用 `--no-install` 重跑脚本
3. 不要尝试用不同的安装方式绕过系统安装；实在不行让用户手动装好后只做配置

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

- `scripts/setup_mihomo.sh` — 跨平台安装配置脚本，接受安装包路径、配置源和选项
- `README.md` — 面向新用户的快速开始、平台对照表和常见问题
- `assets/proxy.sh` — 已调试好的代理助手，实现 `proxy on/off/status/node/nodes/use/delay/auto/import/update/ip/conns/test`
- `assets/proxy` — PATH 中的可执行薄封装，供非交互式场景使用
- `references/commands.md` — 命令表、文件布局、控制接口与排障说明；遇到节点切换、选择组变化、geodata 缺失等问题时读取
- `AGENTS.md` / `CLAUDE.md` — 面向非 CodeBuddy 编码 agent 的通用入口说明

## Constraints

- 不得在回复中输出配置里的节点名、UUID、密钥等敏感内容。
- 默认启用规则模式而非全局模式；默认关闭 TUN，不接管系统全局流量。
- 助手脚本只影响当前 shell 的环境变量与当前用户的 `verge-mihomo` 进程。
- 配置文件是静态快照，不会自动更新订阅；节点集体失效时提示用户更新配置并重跑 `proxy restart`。
