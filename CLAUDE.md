# Claude Code instructions

Follow `AGENTS.md` in this repository for the full workflow. Key points:

- Set up headless Clash Verge Rev / Mihomo from a user-provided `.deb` and a user-provided `config.yaml`.
- **Never create, download, print, or commit `config.yaml`.** The user must supply it; it contains credentials.
- Run `bash scripts/setup_mihomo.sh <deb路径> <config.yaml路径>`.
- If non-interactive `sudo` fails, ask the user to run `sudo apt install -y <deb路径>` in a real terminal, then rerun with `--no-install`.
- Verify with `proxy on`, `proxy node`, `proxy test`, `proxy off`.
- `proxy on/off` also manages git proxy settings and restores previous values.
- Verified deb source: <https://github.com/clash-verge-rev/clash-verge-rev/releases/tag/v2.5.10>
- Keep network operations short; do not add YAML/deb/log files to git.
