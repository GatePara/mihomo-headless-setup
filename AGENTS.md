# Agent instructions

This repository provides a headless Clash Verge Rev / Mihomo proxy setup. It installs a Debian package and configures terminal-only proxy usage from a user-supplied YAML config.

## Scope and hard rules

- Debian/Ubuntu only. Requires `bash`, `python3`, `curl`, `nc`, `sudo`, and `apt`.
- **`config.yaml` is always supplied by the user.** This repository contains no YAML, never downloads a subscription, and never prints or commits config contents. The config contains node addresses and credentials.
- Verified package source: Clash Verge Rev v2.5.10, <https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>
- Default setup is rule mode with TUN disabled; traffic is proxied through shell environment variables and git config, not system-wide.

## Primary workflow

1. Confirm the user has provided both a `.deb` path and their own `config.yaml` path.
2. Run:

   ```bash
   bash scripts/setup_mihomo.sh <deb路径> <config.yaml路径>
   ```

3. If `sudo` requires a password in a non-interactive session, ask the user to run `sudo apt install -y <deb路径>` in a normal terminal, then rerun the script with `--no-install`.
4. Verify in a new interactive shell:

   ```bash
   proxy on
   proxy node
   proxy test
   proxy off
   ```

5. Report installed paths, available commands, mode, TUN status, and ports. Never echo YAML contents.

## After installation

`proxy on` starts mihomo, exports `http_proxy/https_proxy/all_proxy/no_proxy`, and temporarily configures git (`http.proxy`, `https.proxy`, `core.sshCommand`). `proxy off` restores the previous values and stops mihomo. Keep `on`/`off` in the same shell session.

Commands: `on`, `off`, `status`, `node`, `nodes`, `use <序号|名称>`, `delay [名称]`, `ip`, `conns`, `test`, `restart`.

## Safety

- `.gitignore` blocks `*.yaml`, `*.deb`, logs, and cache files. Do not force-add them.
- Keep network attempts short (around 10 seconds) when the environment lacks direct internet.
- Do not use alternative "extract the deb into home" tricks to bypass system installation.
