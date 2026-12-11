# mihomo 终端代理命令参考

## 安装后的文件布局

```
~/.config/mihomo/
├── config.yaml      # 主配置（权限 600）
├── geosite.dat
├── geoip.dat
├── Country.mmdb
├── ASN.mmdb
├── proxy.sh         # 可 source 的助手脚本
├── proxy.pid
└── proxy.log
~/.local/bin/proxy   # PATH 中的可执行入口
```

## 安装脚本支持的平台

| 系统 | 安装包 | 安装方式 |
|------|--------|----------|
| Debian / Ubuntu / Mint | `.deb` | `apt` 或 `dpkg` |
| Fedora / RHEL / Rocky / openSUSE | `.rpm` | `dnf` / `yum` / `zypper` |
| Arch / Manjaro | `.pkg.tar.*` | `pacman -U` |
| macOS | `.dmg` / `.zip` | `/Applications` 或 `~/Applications` |
| 通用 | `.AppImage` / `.tar.*` | 可执行或解压到 `~/.local/opt/mihomo` |
| 已安装应用 | `none --no-install` | 跳过安装，只做配置 |

核心二进制自动探测顺序：`verge-mihomo`、`mihomo`、`clash-meta`、`clash`，也可用 `MIHOMO_BIN` 显式指定。

## 安装脚本配置来源优先级

1. `setup_mihomo.sh <安装包> <订阅链接>`：按订阅导入，保存 `subscription.url`
2. `setup_mihomo.sh <安装包> <本地yaml>`：手动导入，并清除旧的 `subscription.url`
3. `setup_mihomo.sh <安装包>`：不传配置时，自动使用已保存的 `subscription.url`

订阅链接支持明文 YAML、base64、base64+gzip；下载失败或校验失败时不会替换原配置。

## proxy 命令

| 命令 | 作用 |
|------|------|
| `proxy on` | 启动 mihomo 并设置当前 shell 的代理环境变量 |
| `proxy off` | 还原环境变量并停止 mihomo |
| `proxy status` | 查看进程、当前节点、模式、环境变量 |
| `proxy node` | 只显示当前节点、选择组、模式 |
| `proxy nodes` | 列出所有可选节点，`*` 表示当前 |
| `proxy use <序号\|名称>` | 切换节点，并读回确认 |
| `proxy delay [节点名]` | 测试当前或指定节点延迟 |
| `proxy auto [关键字]` | 并发测试匹配节点，自动切换到延迟最低的可用节点 |
| `proxy import <链接>` | 从订阅链接导入配置并保存链接 |
| `proxy update` | 用已保存的订阅链接重新拉取并生效 |
| `proxy ip` | 对比经代理出口 IP 与直连 IP |
| `proxy conns` | 查看活动连接实际命中的规则与节点 |
| `proxy test` | 经代理访问 google.com 做端到端测试 |
| `proxy restart` | 重启后台进程（不改变当前 shell 环境变量） |

## 典型流程

```bash
source ~/.config/mihomo/proxy.sh   # 新终端不需要
proxy on
proxy node
proxy nodes | head -20
proxy use 12
proxy delay
proxy ip
proxy conns
proxy off
```

## 自动选择可用节点

```bash
proxy auto 日本      # 只对名称含“日本”的节点测速，切到最快可用节点
proxy auto           # 对所有节点测速
```

可调参数（环境变量）：

- `MIHOMO_AUTO_TIMEOUT`：单节点测速超时，毫秒，默认 `3000`
- `MIHOMO_AUTO_PARALLEL`：并发数，默认 `8`

```bash
MIHOMO_AUTO_TIMEOUT=1200 MIHOMO_AUTO_PARALLEL=12 proxy auto 日本
```

## 订阅链接导入与更新

```bash
proxy import https://example.com/subscription.yaml
proxy update
```

- 支持明文 YAML、base64，以及 base64 包裹的 gzip 内容
- 新配置先写入临时文件，通过 `verge-mihomo -t` 校验后才替换旧配置
- 旧配置自动备份为 `config.yaml.bak.<时间戳>`
- 订阅链接保存在 `~/.config/mihomo/subscription.url`（权限 600，可能含 token，勿外泄）
- 若 mihomo 正在运行，导入后自动重启加载新配置
- 拉取使用 HTTP/1.1 并自动重试 3 次；超时可用 `MIHOMO_FETCH_TIMEOUT` 调整，默认 40 秒

注意：导入链接只在当前机器保存，不会写入代码仓库。

## 关键行为

- 脚本使用 `verge-mihomo -d ~/.config/mihomo -f ~/.config/mihomo/config.yaml`。
- 默认模式来自配置的 `mode`，通常是 `Rule`；`GLOBAL` 选择器只在全局模式下生效。
- TUN 默认关闭，不接管系统流量；终端代理靠 `http_proxy/https_proxy/all_proxy`。
- `proxy on` 会临时设置 git 全局 `http.proxy`、`https.proxy` 和 `core.sshCommand`，`proxy off` 会恢复为开启前的值。
- `allow-lan: false` 时只监听 `127.0.0.1`。
- 外部控制接口为 `http://127.0.0.1:9091`（无 secret）。

## 常见问题

**安装时 sudo 需要密码且当前不是交互终端**：`setup_mihomo.sh` 会打印手动安装命令并退出；让用户在普通终端执行 `sudo apt install -y <deb>`，然后用 `--no-install` 重跑。

**配置校验失败提示缺少 GeoSite.dat**：把 `geosite.dat/geoip.dat` 放进配置目录；安装脚本会尝试从 Clash Verge 资源目录复制。若环境无法访问 GitHub 下载规则数据，必须本地提供。

**节点选择不生效**：`proxy use` 会读回 `now` 字段确认。若切换后仍走旧节点，用 `proxy node` 查看当前选择组名；配置更换后组名可能变化，可设置 `MIHOMO_SELECTOR` 覆盖，助手脚本也会自动识别含“手动”的选择器组。

**`proxy off` 后仍有代理**：检查是否有其他 shell 会话执行过 `proxy on`；助手脚本只管理当前 shell 的环境变量和当前用户的 `verge-mihomo` 进程。

**想让代理随终端自动开启**：在 shell 配置里手动加入 `proxy on`，但注意这会影响所有新终端，谨慎使用。

## 使用的控制接口

- `GET /configs` — 模式、端口、TUN 状态
- `GET /proxies` — 所有代理与选择组
- `GET /proxies/<encoded-group>` — 选择组当前节点与候选列表
- `PUT /proxies/<encoded-group>` — 切换节点，body 为 `{"name":"..."}`
- `GET /proxies/<encoded-node>/delay` — 节点延迟
- `GET /connections` — 活动连接的规则与 `chains` 实际节点
