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
