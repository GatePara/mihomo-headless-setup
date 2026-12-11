#!/usr/bin/env bash
# 从安装包 + 配置源完成 mihomo 兼容代理的端到端安装配置
set -euo pipefail

die()  { printf '错误: %s\n' "$*" >&2; exit 1; }
info() { printf '[setup] %s\n' "$*"; }
warn() { printf '[警告] %s\n' "$*" >&2; }

_fetch_config() {
  local url="$1" dest="$2" raw="${2}.raw"
  if ! curl -fsSL --http1.1 --retry 3 --retry-all-errors \
      --max-time "${MIHOMO_FETCH_TIMEOUT:-40}" -o "$raw" "$url"; then
    rm -f "$raw"
    die "下载配置失败: $url"
  fi
  if ! python3 - "$raw" "$dest" <<'PY'
import base64, gzip, re, sys

raw_path, out_path = sys.argv[1], sys.argv[2]
data = open(raw_path, "rb").read()

def looks_like_clash(text):
    return ("proxies:" in text or "proxy-groups:" in text) and \
           ("port:" in text or "rules:" in text or "proxy-groups:" in text)

candidates = []
try:
    candidates.append(data.decode("utf-8-sig"))
except UnicodeDecodeError:
    pass
try:
    compact = re.sub(rb"\s+", b"", data)
    decoded = base64.b64decode(compact, validate=True)
    if decoded[:2] == b"\x1f\x8b":
        try:
            decoded = gzip.decompress(decoded)
        except Exception:
            pass
    candidates.append(decoded.decode("utf-8-sig"))
except Exception:
    pass

for text in candidates:
    if looks_like_clash(text):
        with open(out_path, "w", encoding="utf-8") as f:
            f.write(text)
        sys.exit(0)
sys.exit(1)
PY
  then
    rm -f "$raw" "$dest"
    die "配置内容无法识别（既不是明文 YAML，也不是 base64/gzip 订阅）"
  fi
  rm -f "$raw"
}

detect_platform() {
  local os id like
  os="$(uname -s 2>/dev/null || printf '')"
  case "$os" in
    Linux)
      id=""
      like=""
      if [[ -r /etc/os-release ]]; then
        id="$(. /etc/os-release; printf '%s' "${ID:-}")"
        like="$(. /etc/os-release; printf '%s' "${ID_LIKE:-}")"
      fi
      case " $id $like " in
        *debian*|*ubuntu*|*mint*|*raspbian*) printf '%s' debian ;;
        *fedora*|*rhel*|*centos*|*rocky*|*alma*|*suse*|*opensuse*) printf '%s' rpm ;;
        *arch*|*manjaro*|*endeavouros*) printf '%s' arch ;;
        *) printf '%s' linux-generic ;;
      esac
      ;;
    Darwin)   printf '%s' macos ;;
    MINGW*|MSYS*|CYGWIN*) printf '%s' windows ;;
    *)        printf '%s' unknown ;;
  esac
}

pkg_kind_from_file() {
  case "${1,,}" in
    *.deb)                                      printf '%s' deb ;;
    *.rpm)                                      printf '%s' rpm ;;
    *.pkg.tar.*|*.pkg.tar.zst)                   printf '%s' arch ;;
    *.dmg)                                      printf '%s' dmg ;;
    *.zip)                                      printf '%s' zip ;;
    *.appimage)                                 printf '%s' appimage ;;
    *.tar.gz|*.tgz|*.tar.xz|*.txz|*.tar.zst)    printf '%s' tarball ;;
    *)                                          printf '%s' unknown ;;
  esac
}

run_privileged() {
  if [[ $EUID -eq 0 ]]; then
    "$@"
    return
  fi
  if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo -n "$@"
    return
  fi
  printf '需要管理员权限。请在普通终端执行:\n  sudo' >&2
  printf ' %q' "$@" >&2
  printf '\n然后加 --no-install 重新运行本脚本。\n' >&2
  exit 2
}

install_package() {
  local file="$1" kind="$2" vol app dest
  case "$kind" in
    deb)
      if command -v apt >/dev/null 2>&1; then
        run_privileged apt install -y "$file"
      elif command -v dpkg >/dev/null 2>&1; then
        run_privileged dpkg -i "$file"
      else
        die "未找到 apt 或 dpkg，无法安装 .deb；请手动安装后加 --no-install"
      fi
      ;;
    rpm)
      if command -v dnf >/dev/null 2>&1; then
        run_privileged dnf install -y "$file"
      elif command -v yum >/dev/null 2>&1; then
        run_privileged yum install -y "$file"
      elif command -v zypper >/dev/null 2>&1; then
        run_privileged zypper --non-interactive install "$file"
      else
        die "未找到 dnf/yum/zypper，无法安装 .rpm；请手动安装后加 --no-install"
      fi
      ;;
    arch)
      command -v pacman >/dev/null 2>&1 || die "未找到 pacman；请手动安装后加 --no-install"
      run_privileged pacman -U --noconfirm "$file"
      ;;
    dmg)
      command -v hdiutil >/dev/null 2>&1 || die "未找到 hdiutil；请手动安装后加 --no-install"
      vol="$(hdiutil attach "$file" 2>/dev/null | awk '/Volumes/ {print $3}' | head -1)"
      [[ -n "$vol" ]] || die "无法挂载 DMG: $file"
      app="$(find "$vol" -maxdepth 2 -type d -name '*.app' 2>/dev/null | head -1)"
      [[ -n "$app" ]] || die "DMG 中未找到 .app"
      mkdir -p /Applications
      run_privileged cp -R "$app" /Applications/
      hdiutil detach "$vol" >/dev/null 2>&1 || true
      ;;
    zip)
      command -v unzip >/dev/null 2>&1 || die "未找到 unzip；请手动解压后加 --no-install"
      dest="${HOME}/Applications"
      mkdir -p "$dest"
      unzip -q -o "$file" -d "$dest"
      info "已解压到 $dest"
      ;;
    appimage)
      chmod +x "$file"
      info "AppImage 已可执行: $file（请按应用说明首次运行）"
      ;;
    tarball)
      dest="${HOME}/.local/opt/mihomo"
      mkdir -p "$dest"
      tar -xf "$file" -C "$dest"
      info "已解压到 $dest；如其中不含 mihomo 核心，请用 MIHOMO_BIN 指定"
      ;;
    *)
      die "不支持的安装包类型: $file。请手动安装后加 --no-install"
      ;;
  esac
}

detect_mihomo_bin() {
  local candidate
  if [[ -n "${MIHOMO_BIN:-}" ]]; then
    if [[ -x "$MIHOMO_BIN" ]]; then printf '%s' "$MIHOMO_BIN"; return; fi
    candidate="$(command -v "$MIHOMO_BIN" 2>/dev/null || true)"
    if [[ -n "$candidate" ]]; then printf '%s' "$candidate"; return; fi
  fi
  for candidate in verge-mihomo mihomo clash-meta clash; do
    candidate="$(command -v "$candidate" 2>/dev/null || true)"
    if [[ -n "$candidate" ]]; then printf '%s' "$candidate"; return; fi
  done
  for candidate in \
      /usr/bin/verge-mihomo /usr/local/bin/mihomo /usr/local/bin/verge-mihomo \
      "$HOME/.local/bin/mihomo" "$HOME/.local/bin/verge-mihomo" \
      "$HOME/.local/opt/mihomo/mihomo" \
      "/Applications/Clash Verge.app/Contents/MacOS/verge-mihomo" \
      "$HOME/Applications/Clash Verge.app/Contents/MacOS/verge-mihomo"; do
    [[ -x "$candidate" ]] && { printf '%s' "$candidate"; return; }
  done
  candidate="$(find /Applications "$HOME/Applications" "$HOME/.local" -maxdepth 5 \
      -type f \( -name verge-mihomo -o -name mihomo -o -name clash-meta \) 2>/dev/null | head -1 || true)"
  [[ -n "$candidate" ]] && printf '%s' "$candidate"
}

usage() {
  cat <<'EOF'
用法: setup_mihomo.sh <安装包路径> [订阅链接|config.yaml路径] [选项]

安装包支持:
  .deb        Debian / Ubuntu / Mint / Raspbian（apt 或 dpkg）
  .rpm        Fedora / RHEL / Rocky / Alma / openSUSE（dnf / yum / zypper）
  .pkg.tar.*  Arch / Manjaro / EndeavourOS（pacman）
  .dmg / .zip macOS（复制到 /Applications 或 ~/Applications）
  .AppImage / .tar.gz / .tgz / .tar.xz / .tar.zst  通用解压/可执行
  其他格式请手动安装，然后加 --no-install

配置来源优先级:
  1. 第二个参数是 http(s):// 或 file:// 链接时，按订阅链接导入
  2. 第二个参数是本地 YAML 路径时，按手动配置导入
  3. 不传第二个参数时，使用已保存的 ~/.config/mihomo/subscription.url

选项:
  --no-install    跳过安装（应用已安装，或无法自动安装时用）
  --move-config   移动本地 YAML 而不是复制（订阅链接无效）
  -h, --help      显示帮助

可用环境变量:
  MIHOMO_HOME          配置目录，默认 $HOME/.config/mihomo
  BIN_DIR              proxy 命令目录，默认 $HOME/.local/bin
  BASHRC               要写入加载行的 shell 配置，默认 $HOME/.bashrc
  MIHOMO_BIN            mihomo 核心可执行文件（默认自动探测）
  MIHOMO_PKG_KIND       强制安装包类型: deb/rpm/arch/dmg/zip/appimage/tarball
  MIHOMO_FETCH_TIMEOUT  订阅下载超时，默认 40 秒
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

[[ $# -ge 1 ]] || { usage; exit 2; }
INSTALLER="$1"
shift
CONFIG=""
if [[ $# -gt 0 && "$1" != --* && "$1" != -h ]]; then
  CONFIG="$1"
  shift
fi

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

command -v python3 >/dev/null 2>&1 || die "缺少 python3（代理脚本依赖它解析 API）"
command -v curl    >/dev/null 2>&1 || warn "缺少 curl，配置下载和连通性测试不可用"

if (( ! NO_INSTALL )); then
  [[ -f "$INSTALLER" ]] || die "安装包不存在: $INSTALLER"
  PLATFORM="$(detect_platform)"
  PKG_KIND="${MIHOMO_PKG_KIND:-$(pkg_kind_from_file "$INSTALLER")}"
  info "平台=$PLATFORM，安装包类型=$PKG_KIND"
  install_package "$INSTALLER" "$PKG_KIND"
else
  info "跳过安装包处理（--no-install）"
fi

MIHOMO_BIN="$(detect_mihomo_bin)"
[[ -n "$MIHOMO_BIN" && -x "$MIHOMO_BIN" ]] || \
  die "找不到 mihomo 兼容核心。请安装应用，或用 MIHOMO_BIN=/path/to/mihomo 指定后重试"
info "使用核心: $MIHOMO_BIN"

MIHOMO_HOME="${MIHOMO_HOME:-$HOME/.config/mihomo}"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
BASHRC="${BASHRC:-$HOME/.bashrc}"
mkdir -p "$MIHOMO_HOME" "$BIN_DIR"

SUB_URL=""
if [[ -z "$CONFIG" ]]; then
  if [[ -f "$MIHOMO_HOME/subscription.url" ]]; then
    SUB_URL="$(cat "$MIHOMO_HOME/subscription.url")"
    [[ -n "$SUB_URL" ]] || die "已保存的订阅链接为空，请重新传入链接"
    info "未指定配置，优先使用已保存的订阅链接"
  else
    die "请提供订阅链接或本地 YAML 路径（也可先保存 $MIHOMO_HOME/subscription.url）"
  fi
elif [[ "$CONFIG" =~ ^(https?|file):// ]]; then
  SUB_URL="$CONFIG"
  info "使用订阅链接导入配置"
else
  [[ -f "$CONFIG" ]] || die "配置文件不存在: $CONFIG"
  info "使用本地 YAML 配置: $CONFIG"
fi

TMP_CONFIG="$MIHOMO_HOME/config.yaml.setup.$$"
if [[ -n "$SUB_URL" ]]; then
  _fetch_config "$SUB_URL" "$TMP_CONFIG"
  printf '%s\n' "$SUB_URL" > "$MIHOMO_HOME/subscription.url"
  chmod 600 "$MIHOMO_HOME/subscription.url"
else
  if (( MOVE_CONFIG )); then
    mv "$CONFIG" "$TMP_CONFIG"
  else
    cp "$CONFIG" "$TMP_CONFIG"
  fi
  rm -f "$MIHOMO_HOME/subscription.url"
fi

if [[ -f "$MIHOMO_HOME/config.yaml" ]]; then
  BACKUP="$MIHOMO_HOME/config.yaml.bak.$(date +%Y%m%d%H%M%S)"
  cp -p "$MIHOMO_HOME/config.yaml" "$BACKUP"
  info "已备份原配置: $BACKUP"
fi
mv "$TMP_CONFIG" "$MIHOMO_HOME/config.yaml"
chmod 600 "$MIHOMO_HOME/config.yaml"
info "配置已就位: $MIHOMO_HOME/config.yaml"

GEO_SOURCES=(
  "/usr/lib/Clash Verge/resources"
  "/usr/share/clash-verge"
  "/usr/share/mihomo"
  "$HOME/.local/share/io.github.clash-verge-rev.clash-verge-rev"
  "$HOME/.config/clash-verge"
  "$HOME/.config/clash"
  "$HOME/Applications/Clash Verge.app/Contents/Resources"
  "/Applications/Clash Verge.app/Contents/Resources"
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
    found="$(find /usr/lib /usr/share /Applications "$HOME/.local/share" "$HOME/Applications" \
      -maxdepth 6 -name "$f" -print 2>/dev/null | head -1 || true)"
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

sed -i "s|^MIHOMO_HOME=.*|MIHOMO_HOME=\"$MIHOMO_HOME\"|" "$MIHOMO_HOME/proxy.sh"
sed -i "s|^MIHOMO_BIN=.*|MIHOMO_BIN=\"$MIHOMO_BIN\"|" "$MIHOMO_HOME/proxy.sh"
sed -i "s|\$HOME/.config/mihomo/proxy.sh|$MIHOMO_HOME/proxy.sh|g; s|~/.config/mihomo/proxy.sh|$MIHOMO_HOME/proxy.sh|g" "$BIN_DIR/proxy"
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
  proxy on / off / status / node / nodes / use <序号|名称> / delay / auto [关键字] / import <链接> / update / ip / conns / test
当前终端如需立即使用: source "$MIHOMO_HOME/proxy.sh"
EOF
