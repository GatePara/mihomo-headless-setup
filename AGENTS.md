# Agent instructions

This repository sets up a headless mihomo-compatible proxy. It installs a client package on Linux/macOS and configures terminal-only proxy usage from a user-supplied subscription URL or YAML file.

## Scope and hard rules

- Supported installers: `.deb` (apt/dpkg), `.rpm` (dnf/yum/zypper), `.pkg.tar.*` (pacman), `.dmg`/`.zip` (macOS), `.AppImage`/`.tar.*` (generic). Use `--no-install` when the app is already installed.
- Requires `bash`, `python3`, and `curl`; `nc` is used for git-over-SSH proxying. Native Windows is not fully supported; use WSL.
- **Config is always supplied by the user.** Prefer a subscription URL; otherwise a local Clash/Mihomo YAML file. If neither is passed, use the saved `~/.config/mihomo/subscription.url`. Never print or commit config contents: they may contain tokens, node addresses, and UUIDs.
- Verified package source: Clash Verge Rev v2.5.10, <https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>
- Default setup is rule mode with TUN disabled; traffic is proxied through shell environment variables and git config, not system-wide.

## Primary workflow

1. Confirm the user has provided an installer path (or already has the app installed) and a config source.
2. Run:

   ```bash
   # 优先：订阅链接
   bash scripts/setup_mihomo.sh <安装包> <订阅链接>

   # 已保存订阅时可省略配置参数；应用已装好时用 none + --no-install
   bash scripts/setup_mihomo.sh <安装包>
   bash scripts/setup_mihomo.sh none <订阅链接> --no-install

   # 回退：本地 YAML
   bash scripts/setup_mihomo.sh <安装包> <config.yaml路径>
   ```

3. If `sudo` requires a password in a non-interactive session, the script prints the exact command for the current platform. Ask the user to run it in a normal terminal, then rerun with `--no-install`.
4. If no compatible core is found, ask the user to set `MIHOMO_BIN=/path/to/mihomo`.
5. Verify in a new interactive shell:

   ```bash
   proxy on
   proxy node
   proxy test
   proxy off
   ```

6. Report installed paths, available commands, mode, TUN status, and ports. Never echo config contents or subscription URLs.

## After installation

`proxy on` starts mihomo, exports `http_proxy/https_proxy/all_proxy/no_proxy`, and temporarily configures git (`http.proxy`, `https.proxy`, `core.sshCommand`). `proxy off` restores the previous values and stops mihomo. Keep `on`/`off` in the same shell session.

Commands: `on`, `off`, `status`, `node`, `nodes`, `use <序号|名称>`, `delay [名称]`, `auto [关键字]`, `import <订阅链接>`, `update`, `ip`, `conns`, `test`, `restart`. `auto` tests matching nodes in parallel and switches to the lowest-latency reachable one. `import`/`update` fetch a subscription URL and validate it before replacing the config.

## Safety

- `.gitignore` blocks `*.yaml`, `*.deb`, logs, and cache files. Do not force-add them.
- Keep network attempts short unless downloading a subscription; use `MIHOMO_FETCH_TIMEOUT` for slow links.
- Do not bypass system installation by extracting packages into the home directory unless the user explicitly asks for a portable setup.
