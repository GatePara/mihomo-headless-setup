# mihomo 终端代理，一键配置

把「安装包 + 订阅链接」变成终端里可直接开关的代理。**不需要图形界面**，也不改系统全局流量。

## 30 秒快速开始

### 1. 准备两样东西

1. **安装包**（下面有平台对照表）
2. **订阅链接**（推荐）或你自己的 `config.yaml`

> 本仓库不包含任何订阅链接、YAML 配置或节点信息。链接和配置都由你自己提供，可能含 token/UUID，请勿提交到仓库。

### 2. 一键安装

```bash
# 有安装包时：安装应用 + 导入订阅
bash scripts/setup_mihomo.sh <安装包路径> <订阅链接>

# 应用已经装好了：用 none 占位，跳过安装
bash scripts/setup_mihomo.sh none <订阅链接> --no-install
```

安装脚本会自动：

- 识别安装包类型并安装
- 下载订阅、校验 YAML、保存到 `~/.config/mihomo/config.yaml`
- 保存订阅链接，以后可以直接 `proxy update`
- 准备规则数据、安装 `proxy` 命令

### 3. 日常使用

```bash
proxy on          # 开代理（同时设置终端和 git 的代理）
proxy node        # 看当前用的是哪个节点
proxy auto 日本   # 自动测速并切到“日本”节点里最快的可用节点
proxy off         # 关代理，恢复原设置
```

常用命令：

| 命令 | 做什么 |
|------|--------|
| `proxy on` / `proxy off` | 开关代理 |
| `proxy status` | 看进程、节点、模式、端口 |
| `proxy node` | 只看当前节点 |
| `proxy nodes` | 列出所有节点，`*` 是当前节点 |
| `proxy use 5` | 切换到第 5 个节点 |
| `proxy auto 日本` | 在名称含“日本”的节点中测速并切到最快可用节点 |
| `proxy delay` | 测当前节点延迟 |
| `proxy ip` | 看出口 IP |
| `proxy conns` | 看当前连接实际走的节点 |
| `proxy import <链接>` | 换一个新的订阅链接 |
| `proxy update` | 用已保存的链接更新配置 |

新开终端会自动加载 `proxy` 命令；当前终端首次使用请先执行：

```bash
source ~/.config/mihomo/proxy.sh
```

---

## 支持的平台和安装包

| 系统 | 安装包 | 自动安装方式 |
|------|--------|--------------|
| Debian / Ubuntu / Mint / Raspbian | `.deb` | `apt` 或 `dpkg` |
| Fedora / RHEL / Rocky / Alma / openSUSE | `.rpm` | `dnf` / `yum` / `zypper` |
| Arch / Manjaro / EndeavourOS | `.pkg.tar.zst` | `pacman -U` |
| macOS | `.dmg` / `.zip` | 复制到 `/Applications` 或 `~/Applications` |
| 通用 Linux | `.AppImage` / `.tar.gz` / `.tgz` / `.tar.xz` / `.tar.zst` | 标记为可执行或解压到 `~/.local/opt/mihomo` |
| 其他情况 | 任意 | 手动安装后加 `--no-install` |

说明：

- 脚本会自动探测 `verge-mihomo`、`mihomo`、`clash-meta`、`clash` 等核心；如果都不在 PATH 中，用 `MIHOMO_BIN=/path/to/mihomo` 指定。
- 无管理员权限或不想自动安装时，先手动安装应用，再用 `--no-install`。
- Windows 原生环境不在完整支持范围内；WSL 中按 Linux 流程使用。

---

## 配置从哪里来？

优先级是：

1. 命令里传的订阅链接（`http://`、`https://`、`file://`）
2. 命令里传的本地 YAML 文件
3. 不传配置时，读取已保存的 `~/.config/mihomo/subscription.url`

```bash
# 订阅链接（推荐，可随时 update）
bash scripts/setup_mihomo.sh <安装包> <订阅链接>

# 本地 YAML（会清除已保存的订阅链接）
bash scripts/setup_mihomo.sh <安装包> /path/to/config.yaml

# 已保存订阅链接，直接更新
bash scripts/setup_mihomo.sh <安装包>
```

订阅支持明文 YAML、base64、base64 + gzip。新配置必须先通过 `verge-mihomo -t` 校验才会替换旧配置。

---

## 已验证的安装包来源

Clash Verge Rev v2.5.10：

<https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>

其他兼容 Mihomo 核心的客户端也可以；只要能找到可执行核心即可。

---

## 常见问题

**提示找不到 mihomo 核心**

```bash
MIHOMO_BIN=/path/to/mihomo bash scripts/setup_mihomo.sh none <订阅链接> --no-install
```

**sudo 需要密码，当前又不是交互终端**

按脚本提示在普通终端手动安装，然后加 `--no-install` 重跑。

**订阅下载失败或很慢**

```bash
MIHOMO_FETCH_TIMEOUT=60 proxy update
```

**节点全部失效**

```bash
proxy update
proxy auto 日本
```

---

## 给 AI 用

- CodeBuddy：放到 `~/.codebuddy/skills/mihomo-headless-setup/`
- Codex CLI / Cursor / Cline / Aider：读 `AGENTS.md`
- Claude Code：读 `CLAUDE.md`
- 其他 AI：让它执行 `bash <仓库路径>/scripts/setup_mihomo.sh <安装包> <订阅链接>`
