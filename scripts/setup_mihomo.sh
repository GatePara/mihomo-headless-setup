#!/usr/bin/env bash
# 从 deb 包 + YAML 配置完成 mihomo 无界面代理的端到端安装配置
set -euo pipefail

die()  { printf '错误: %s\n' "$*" >&2; exit 1; }
info() { printf '[setup] %s\n' "$*"; }
warn() { printf '[警告] %s\n' "$*" >&2; }

usage() {
  cat <<'EOF'
用法: setup_mihomo.sh <deb包路径> <配置文件路径> [选项]

选项:
  --no-install    跳过 deb 安装（已手动 sudo apt install 过时用）
  --move-config   移动配置而不是复制（默认复制）
  -h, --help      显示帮助

可用环境变量:
  MIHOMO_HOME  配置目录，默认 $HOME/.config/mihomo
  BIN_DIR      proxy 命令目录，默认 $HOME/.local/bin
  BASHRC       要写入加载行的 shell 配置，默认 $HOME/.bashrc
  MIHOMO_BIN    mihomo 核心可执行文件，默认 verge-mihomo
EOF
}

[[ $# -ge 2 ]] || { usage; exit 2; }
DEB="$1"
CONFIG="$2"
shift 2

NO_INSTALL=0
MOVE_CONFIG=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-install)  NO_INSTALL=1 ;;
    --move-config) MOVE_CONFIG=1 ;;
    -h|--help)     usage; exit 0 ;;
    *)             die "未知参数: $1" ;;
  esac
  shift
done

command -v dpkg-deb >/dev/null 2>&1 || die "缺少 dpkg-deb"
command -v python3  >/dev/null 2>&1 || die "缺少 python3（代理脚本依赖它解析 API）"
command -v curl     >/dev/null 2>&1 || warn "缺少 curl，连通性测试不可用"

[[ -f "$DEB" ]]    || die "deb 包不存在: $DEB"
[[ -f "$CONFIG" ]] || die "配置文件不存在: $CONFIG"

PKG="$(dpkg-deb -f "$DEB" Package 2>/dev/null || true)"
ARCH="$(dpkg-deb -f "$DEB" Architecture 2>/dev/null || true)"
[[ -n "$PKG" ]] || die "无法从 deb 包读取包名"
SYS_ARCH="$(dpkg --print-architecture)"
if [[ -n "$ARCH" && "$ARCH" != "all" && "$ARCH" != "$SYS_ARCH" ]]; then
  die "架构不匹配: 包=$ARCH，系统=$SYS_ARCH"
fi
info "检测到包: $PKG ($ARCH)"

if (( NO_INSTALL )); then
  info "跳过 deb 安装（--no-install）"
elif dpkg-query -W -f='${Status}' "$PKG" 2>/dev/null | grep -q 'install ok installed'; then
  info "$PKG 已安装，跳过安装步骤"
elif [[ $EUID -eq 0 ]]; then
  info "以 root 安装 $DEB"
  apt install -y "$DEB"
elif sudo -n true 2>/dev/null; then
  info "使用免密 sudo 安装 $DEB"
  sudo -n apt install -y "$DEB"
else
  cat <<EOF
需要先以管理员安装 deb 包。请在普通终端执行：

  sudo apt install -y "$DEB"

然后重新运行本脚本并加上 --no-install：
  $0 "$DEB" "$CONFIG" --no-install
EOF
  exit 2
fi

MIHOMO_BIN="${MIHOMO_BIN:-$(command -v verge-mihomo 2>/dev/null || printf '%s' /usr/bin/verge-mihomo)}"
[[ -x "$MIHOMO_BIN" ]] || die "找不到可执行的 mihomo 核心: $MIHOMO_BIN（可用 MIHOMO_BIN 覆盖）"

MIHOMO_HOME="${MIHOMO_HOME:-$HOME/.config/mihomo}"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
BASHRC="${BASHRC:-$HOME/.bashrc}"
mkdir -p "$MIHOMO_HOME" "$BIN_DIR"

if [[ -f "$MIHOMO_HOME/config.yaml" ]]; then
  BACKUP="$MIHOMO_HOME/config.yaml.bak.$(date +%Y%m%d%H%M%S)"
  cp -p "$MIHOMO_HOME/config.yaml" "$BACKUP"
  info "已备份原配置: $BACKUP"
fi
if (( MOVE_CONFIG )); then
  mv "$CONFIG" "$MIHOMO_HOME/config.yaml"
else
  cp "$CONFIG" "$MIHOMO_HOME/config.yaml"
fi
chmod 600 "$MIHOMO_HOME/config.yaml"
info "配置已就位: $MIHOMO_HOME/config.yaml"

GEO_SOURCES=(
  "/usr/lib/Clash Verge/resources"
  "/usr/share/clash-verge"
  "/usr/share/mihomo"
  "$HOME/.local/share/io.github.clash-verge-rev.clash-verge-rev"
  "$HOME/.config/clash-verge"
  "$HOME/.config/clash"
)
for f in geosite.dat geoip.dat Country.mmdb ASN.mmdb; do
  [[ -f "$MIHOMO_HOME/$f" ]] && continue
  for d in "${GEO_SOURCES[@]}"; do
    if [[ -f "$d/$f" ]]; then
      cp "$d/$f" "$MIHOMO_HOME/$f"
      info "已复制 $f <- $d"
      break
    fi
  done
  if [[ ! -f "$MIHOMO_HOME/$f" ]]; then
    found="$(find /usr/lib /usr/share "$HOME/.local/share" -maxdepth 5 -name "$f" -print 2>/dev/null | head -1 || true)"
    if [[ -n "$found" ]]; then
      cp "$found" "$MIHOMO_HOME/$f"
      info "已复制 $f <- $found"
    else
      warn "缺少 $f，配置校验或运行可能需要联网下载规则数据"
    fi
  fi
done

SKILL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cp "$SKILL_ROOT/assets/proxy.sh" "$MIHOMO_HOME/proxy.sh"
cp "$SKILL_ROOT/assets/proxy" "$BIN_DIR/proxy"
chmod 755 "$MIHOMO_HOME/proxy.sh" "$BIN_DIR/proxy"

if [[ "$MIHOMO_HOME" != "$HOME/.config/mihomo" ]]; then
  sed -i "s|^MIHOMO_HOME=.*|MIHOMO_HOME=\"$MIHOMO_HOME\"|" "$MIHOMO_HOME/proxy.sh"
  sed -i "s|\$HOME/.config/mihomo/proxy.sh|$MIHOMO_HOME/proxy.sh|g; s|~/.config/mihomo/proxy.sh|$MIHOMO_HOME/proxy.sh|g" "$BIN_DIR/proxy"
fi
info "脚本已安装: $MIHOMO_HOME/proxy.sh 和 $BIN_DIR/proxy"

SOURCE_LINE="[ -f \"$MIHOMO_HOME/proxy.sh\" ] && . \"$MIHOMO_HOME/proxy.sh\""
if grep -qF "$MIHOMO_HOME/proxy.sh" "$BASHRC" 2>/dev/null; then
  info "shell 配置已有加载行，跳过写入"
else
  printf '\n# mihomo terminal proxy helpers\n%s\n' "$SOURCE_LINE" >> "$BASHRC"
  info "已写入 $BASHRC"
fi

info "校验配置..."
if ! "$MIHOMO_BIN" -t -d "$MIHOMO_HOME" -f "$MIHOMO_HOME/config.yaml"; then
  die "配置校验失败，请检查 $MIHOMO_HOME/config.yaml 和规则数据文件"
fi

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) warn "$BIN_DIR 不在 PATH 中，请添加: export PATH=\"$BIN_DIR:\$PATH\"" ;;
esac

cat <<EOF

安装完成。
新开终端后可直接用:
  proxy on / off / status / node / nodes / use <序号|名称> / delay / ip / conns / test
当前终端如需立即使用: source "$MIHOMO_HOME/proxy.sh"
EOF
