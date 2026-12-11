# Claude Code instructions

Follow `AGENTS.md` in this repository for the full workflow. Key points:

- Set up a headless mihomo-compatible proxy from a user-provided installer and a user-provided config source. Prefer a subscription URL over a local YAML file.
- Supported installers: `.deb`, `.rpm`, Arch `.pkg.tar.*`, macOS `.dmg`/`.zip`, `.AppImage`, and generic tarballs. Use `--no-install` if the app is already installed.
- **Never create, download, print, or commit config content.** Subscription URLs and YAML files may contain tokens, node addresses, and UUIDs.
- Run `bash scripts/setup_mihomo.sh <安装包> <订阅链接>` or, with a saved subscription, `bash scripts/setup_mihomo.sh <安装包>`.
- If non-interactive `sudo` fails, relay the exact command the script prints and rerun with `--no-install`.
- If no core is found, ask the user to set `MIHOMO_BIN=/path/to/mihomo`.
- Verify with `proxy on`, `proxy node`, `proxy test`, `proxy off`.
- `proxy on/off` also manages git proxy settings and restores previous values.
- Verified package source: <https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>
- Keep network operations bounded; do not add YAML/deb/log files to git.
