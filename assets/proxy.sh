#!/usr/bin/env bash
# mihomo 终端代理助手
# 交互式：source ~/.config/mihomo/proxy.sh 后使用 proxy on/off/status/node/test/ip/conns/nodes/use/delay
# 直接执行：~/.config/mihomo/proxy.sh start|stop|restart|status|node|... （on/start 只管理后台进程）

MIHOMO_HOME="${MIHOMO_HOME:-$HOME/.config/mihomo}"
MIHOMO_BIN="${MIHOMO_BIN:-$(command -v verge-mihomo 2>/dev/null || command -v mihomo 2>/dev/null || command -v clash-meta 2>/dev/null || command -v clash 2>/dev/null || printf '%s' /usr/bin/verge-mihomo)}"
MIHOMO_CONFIG="$MIHOMO_HOME/config.yaml"
MIHOMO_PIDFILE="$MIHOMO_HOME/mihomo.pid"
MIHOMO_LOGFILE="$MIHOMO_HOME/mihomo.log"
MIHOMO_HTTP="http://127.0.0.1:7890"
MIHOMO_SOCKS="socks5://127.0.0.1:7891"
MIHOMO_API="http://127.0.0.1:9091"
MIHOMO_SELECTOR="${MIHOMO_SELECTOR:-🔰 手动选择}"
MIHOMO_NO_PROXY="localhost,127.0.0.1,::1,*.local,.local,192.168.0.0/16,10.0.0.0/8,172.16.0.0/12"

_mihomo_urlencode() {
  python3 -c 'import sys; from urllib.parse import quote; print(quote(sys.argv[1]))' "$1"
}

_mihomo_api_get() {
  curl -sS --max-time 5 "$MIHOMO_API$1"
}

_mihomo_detect_selector() {
  _mihomo_api_get /proxies | python3 -c '
import json, sys
d = json.load(sys.stdin).get("proxies", {})
skip = {"GLOBAL", "🎯 Direct", "🛑 Block", "DIRECT", "REJECT"}
valid = [(n, p) for n, p in d.items()
         if p.get("type") in ("Selector", "Fallback") and n not in skip and p.get("all")]
for name, _ in valid:
    if "手动" in name or name.lower().startswith("manual"):
        print(name)
        sys.exit()
if valid:
    print(valid[0][0])
'
}

_mihomo_resolve_selector() {
  local encoded json
  [[ -n "$MIHOMO_SELECTOR" ]] || MIHOMO_SELECTOR="🔰 手动选择"
  encoded="$(_mihomo_urlencode "$MIHOMO_SELECTOR")"
  json="$(_mihomo_api_get "/proxies/$encoded")"
  if printf '%s' "$json" | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("type") in ("Selector","Fallback") else 1)' 2>/dev/null; then
    return 0
  fi
  MIHOMO_SELECTOR="$(_mihomo_detect_selector)"
  [[ -n "$MIHOMO_SELECTOR" ]] || { printf '未找到可用的节点选择组\n' >&2; return 1; }
  return 0
}

_mihomo_selector_json() {
  _mihomo_resolve_selector || return 1
  _mihomo_api_get "/proxies/$(_mihomo_urlencode "$MIHOMO_SELECTOR")"
}

_mihomo_pid() {
  local pid
  if command -v pgrep >/dev/null 2>&1; then
    pgrep -x -u "$UID" verge-mihomo 2>/dev/null | head -1
    return
  fi
  [[ -f "$MIHOMO_PIDFILE" ]] && cat "$MIHOMO_PIDFILE" 2>/dev/null || true
}

_mihomo_alive() {
  [[ -n "$(_mihomo_pid)" ]]
}

_mihomo_wait_port() {
  local i
  for ((i = 0; i < 40; i++)); do
    (echo > /dev/tcp/127.0.0.1/7890) 2>/dev/null && return 0
    sleep 0.25
  done
  return 1
}

_mihomo_daemon_start() {
  if _mihomo_alive; then
    local running
    running="$(_mihomo_pid)"
    printf '%s\n' "$running" >"$MIHOMO_PIDFILE"
    printf 'mihomo 已在运行 (pid %s)\n' "$running"
    return 0
  fi
  if [[ ! -f "$MIHOMO_CONFIG" ]]; then
    printf '缺少配置文件: %s\n' "$MIHOMO_CONFIG" >&2
    return 1
  fi
  "$MIHOMO_BIN" -d "$MIHOMO_HOME" -f "$MIHOMO_CONFIG" >>"$MIHOMO_LOGFILE" 2>&1 &
  local pid=$!
  printf '%s\n' "$pid" >"$MIHOMO_PIDFILE"
  if ! kill -0 "$pid" 2>/dev/null; then
    printf 'mihomo 启动后立即退出，请查看日志: %s\n' "$MIHOMO_LOGFILE" >&2
    rm -f "$MIHOMO_PIDFILE"
    return 1
  fi
  if _mihomo_wait_port; then
    printf 'mihomo 已启动 (pid %s)，HTTP=%s，SOCKS=%s\n' "$pid" "$MIHOMO_HTTP" "$MIHOMO_SOCKS"
  else
    printf 'mihomo 进程已启动但 7890 端口尚未就绪，请查看日志: %s\n' "$MIHOMO_LOGFILE" >&2
  fi
  return 0
}

_mihomo_daemon_stop() {
  local pid i
  pid="$(_mihomo_pid)"
  if [[ -z "$pid" ]] || ! kill -0 "$pid" 2>/dev/null; then
    printf 'mihomo 未在运行\n'
    rm -f "$MIHOMO_PIDFILE"
    return 0
  fi
  kill "$pid" 2>/dev/null || true
  for ((i = 0; i < 20; i++)); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.2
  done
  if kill -0 "$pid" 2>/dev/null; then
    kill -9 "$pid" 2>/dev/null || true
  fi
  rm -f "$MIHOMO_PIDFILE"
  printf 'mihomo 已停止 (pid %s)\n' "$pid"
}

_mihomo_env_save() {
  _MIHOMO_OLD_HTTP_PROXY="${http_proxy-}"
  _MIHOMO_OLD_HTTPS_PROXY="${https_proxy-}"
  _MIHOMO_OLD_ALL_PROXY="${all_proxy-}"
  _MIHOMO_OLD_NO_PROXY="${no_proxy-}"
  _MIHOMO_OLD_UPPER_HTTP="${HTTP_PROXY-}"
  _MIHOMO_OLD_UPPER_HTTPS="${HTTPS_PROXY-}"
  _MIHOMO_OLD_UPPER_ALL="${ALL_PROXY-}"
  _MIHOMO_OLD_UPPER_NO="${NO_PROXY-}"
  export _MIHOMO_OLD_HTTP_PROXY _MIHOMO_OLD_HTTPS_PROXY _MIHOMO_OLD_ALL_PROXY _MIHOMO_OLD_NO_PROXY \
         _MIHOMO_OLD_UPPER_HTTP _MIHOMO_OLD_UPPER_HTTPS _MIHOMO_OLD_UPPER_ALL _MIHOMO_OLD_UPPER_NO
}

_mihomo_env_restore() {
  local name saved
  while IFS='|' read -r name saved; do
    if [[ -n "${!saved+x}" ]]; then
      export "$name=${!saved}"
    else
      unset "$name"
    fi
    unset "$saved"
  done <<'EOF'
http_proxy|_MIHOMO_OLD_HTTP_PROXY
https_proxy|_MIHOMO_OLD_HTTPS_PROXY
all_proxy|_MIHOMO_OLD_ALL_PROXY
no_proxy|_MIHOMO_OLD_NO_PROXY
HTTP_PROXY|_MIHOMO_OLD_UPPER_HTTP
HTTPS_PROXY|_MIHOMO_OLD_UPPER_HTTPS
ALL_PROXY|_MIHOMO_OLD_UPPER_ALL
NO_PROXY|_MIHOMO_OLD_UPPER_NO
EOF
}

_mihomo_git_save() {
  command -v git >/dev/null 2>&1 || return 0
  _MIHOMO_OLD_GIT_HTTP="$(git config --global --get http.proxy 2>/dev/null || true)"
  _MIHOMO_OLD_GIT_HTTPS="$(git config --global --get https.proxy 2>/dev/null || true)"
  _MIHOMO_OLD_GIT_SSH="$(git config --global --get core.sshCommand 2>/dev/null || true)"
  export _MIHOMO_OLD_GIT_HTTP _MIHOMO_OLD_GIT_HTTPS _MIHOMO_OLD_GIT_SSH
}

_mihomo_git_restore() {
  command -v git >/dev/null 2>&1 || return 0
  local key saved
  while IFS='|' read -r key saved; do
    if [[ -n "${!saved-}" ]]; then
      git config --global "$key" "${!saved}" 2>/dev/null || true
    else
      git config --global --unset "$key" 2>/dev/null || true
    fi
    unset "$saved"
  done <<'EOF'
http.proxy|_MIHOMO_OLD_GIT_HTTP
https.proxy|_MIHOMO_OLD_GIT_HTTPS
core.sshCommand|_MIHOMO_OLD_GIT_SSH
EOF
}

_mihomo_git_apply() {
  command -v git >/dev/null 2>&1 || { printf '[提示] 未找到 git，跳过 git 代理配置\n'; return 0; }
  git config --global http.proxy "$MIHOMO_HTTP"
  git config --global https.proxy "$MIHOMO_HTTP"
  if command -v nc >/dev/null 2>&1; then
    git config --global core.sshCommand \
      "ssh -o ConnectTimeout=5 -o ProxyCommand=\"nc -X connect -x 127.0.0.1:7890 %h %p\""
  else
    printf '[提示] 未找到 nc，SSH 类型 git remote 未配置代理\n'
  fi
}

proxy_on() {
  _mihomo_daemon_start || return 1
  if [[ -z "${_MIHOMO_ENV_ACTIVE-}" ]]; then
    _mihomo_env_save
    _mihomo_git_save
    export _MIHOMO_ENV_ACTIVE=1
  fi
  export http_proxy="$MIHOMO_HTTP" https_proxy="$MIHOMO_HTTP" all_proxy="$MIHOMO_SOCKS"
  export HTTP_PROXY="$MIHOMO_HTTP" HTTPS_PROXY="$MIHOMO_HTTP" ALL_PROXY="$MIHOMO_SOCKS"
  export no_proxy="$MIHOMO_NO_PROXY" NO_PROXY="$MIHOMO_NO_PROXY"
  _mihomo_git_apply
  printf '代理已开启：HTTP/HTTPS=%s，ALL=%s，git 已配置代理\n' "$MIHOMO_HTTP" "$MIHOMO_SOCKS"
}

proxy_off() {
  if [[ -n "${_MIHOMO_ENV_ACTIVE-}" ]]; then
    _mihomo_git_restore
    _mihomo_env_restore
    unset _MIHOMO_ENV_ACTIVE
    printf '代理环境变量与 git 配置已还原\n'
  else
    printf '代理环境变量未由本脚本设置，保持不变\n'
  fi
  _mihomo_daemon_stop
}

proxy_restart() {
  _mihomo_daemon_stop
  _mihomo_daemon_start
}

proxy_status() {
  if _mihomo_alive; then
    printf '后台进程: 运行中 (pid %s)\n' "$(_mihomo_pid)"
    proxy_node
  else
    printf '后台进程: 未运行\n'
    printf '当前节点: <未运行>\n'
  fi
  printf 'http_proxy=%s\nhttps_proxy=%s\nall_proxy=%s\nno_proxy=%s\n' \
    "${http_proxy:-<未设置>}" "${https_proxy:-<未设置>}" "${all_proxy:-<未设置>}" "${no_proxy:-<未设置>}"
  if command -v git >/dev/null 2>&1; then
    printf 'git http.proxy=%s\n' "$(git config --global --get http.proxy 2>/dev/null || printf '<未设置>')"
  fi
  printf '配置: %s\n日志: %s\n' "$MIHOMO_CONFIG" "$MIHOMO_LOGFILE"
}

proxy_test() {
  if ! command -v curl >/dev/null 2>&1; then
    printf '未找到 curl，无法测试\n' >&2
    return 1
  fi
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  curl -sS -o /dev/null -w '通过代理访问: HTTP %{http_code}，耗时 %{time_total}s\n' \
    --max-time 10 -x "$MIHOMO_HTTP" https://www.google.com
}

proxy_node() {
  if ! _mihomo_alive; then
    printf '当前节点: <mihomo 未运行>\n' >&2
    return 1
  fi
  _mihomo_resolve_selector || return 1
  local json now mode
  json="$(_mihomo_selector_json)" || { printf '当前节点: <读取失败>\n' >&2; return 1; }
  now="$(printf '%s' "$json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("now") or "<未知>")' 2>/dev/null)"
  mode="$(_mihomo_api_get /configs | python3 -c 'import json,sys; print(json.load(sys.stdin).get("mode") or "<未知>")' 2>/dev/null)"
  printf '当前节点: %s\n' "${now:-<读取失败>}"
  printf '选择组:   %s\n' "$MIHOMO_SELECTOR"
  printf '模式:     %s\n' "${mode:-<读取失败>}"
}

proxy_nodes() {
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  _mihomo_resolve_selector || return 1
  local json
  json="$(_mihomo_selector_json)" || return 1
  printf '%s' "$json" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(1)
now = d.get("now")
try:
    for i, name in enumerate(d.get("all", []), 1):
        print(("* " if name == now else "  ") + f"{i:3d}. {name}")
except BrokenPipeError:
    pass
'
}

proxy_use() {
  local arg="${1:-}"
  if [[ -z "$arg" ]]; then
    printf '用法: proxy use <序号|节点名>\n' >&2
    return 2
  fi
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  _mihomo_resolve_selector || return 1
  local json target payload enc_selector after
  json="$(_mihomo_selector_json)" || return 1
  if [[ "$arg" =~ ^[0-9]+$ ]]; then
    target="$(printf '%s' "$json" | python3 -c 'import json,sys; a=json.load(sys.stdin)["all"]; i=int(sys.argv[1]); print(a[i-1] if 1 <= i <= len(a) else "")' "$arg")"
    if [[ -z "$target" ]]; then
      printf '序号 %s 超出范围（共 %s 个节点）\n' "$arg" "$(printf '%s' "$json" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["all"]))')" >&2
      return 1
    fi
  else
    target="$arg"
    if ! printf '%s' "$json" | python3 -c 'import json,sys; sys.exit(0 if sys.argv[1] in json.load(sys.stdin)["all"] else 1)' "$target"; then
      printf '未找到节点: %s，可用 proxy nodes 查看列表\n' "$target" >&2
      return 1
    fi
  fi
  payload="$(python3 -c 'import json,sys; print(json.dumps({"name": sys.argv[1]}, ensure_ascii=False))' "$target")"
  enc_selector="$(_mihomo_urlencode "$MIHOMO_SELECTOR")"
  curl -sS --max-time 5 -X PUT "$MIHOMO_API/proxies/$enc_selector" \
    -H 'Content-Type: application/json' -d "$payload" >/dev/null || return 1
  after="$(_mihomo_selector_json | python3 -c 'import json,sys; print(json.load(sys.stdin).get("now") or "")' 2>/dev/null)"
  if [[ "$after" == "$target" ]]; then
    printf '已切换到: %s\n' "$target"
  else
    printf '切换请求已发送，但当前节点为: %s\n' "${after:-<读取失败>}" >&2
    return 1
  fi
}

proxy_delay() {
  local name="${1:-}"
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  _mihomo_resolve_selector || return 1
  local json enc_name
  json="$(_mihomo_selector_json)" || return 1
  if [[ -z "$name" ]]; then
    name="$(printf '%s' "$json" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("now") or "")' 2>/dev/null)"
    [[ -n "$name" ]] || { printf '无法读取当前节点\n' >&2; return 1; }
  fi
  enc_name="$(_mihomo_urlencode "$name")"
  printf '测试节点 %s: ' "$name"
  curl -sS --max-time 8 "$MIHOMO_API/proxies/$enc_name/delay?url=http%3A%2F%2Fwww.gstatic.com%2Fgenerate_204&timeout=5000"
  printf '\n'
}

proxy_auto() {
  local keyword="${1:-}"
  local timeout="${MIHOMO_AUTO_TIMEOUT:-3000}"
  local parallel="${MIHOMO_AUTO_PARALLEL:-8}"
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  _mihomo_resolve_selector || return 1
  local json best delay name
  json="$(_mihomo_selector_json)" || return 1
  best="$(MIHOMO_API="$MIHOMO_API" MIHOMO_AUTO_TIMEOUT="$timeout" MIHOMO_AUTO_PARALLEL="$parallel" \
    python3 -c '
import json, os, sys, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor

api = os.environ.get("MIHOMO_API", "http://127.0.0.1:9091")
timeout_ms = int(os.environ.get("MIHOMO_AUTO_TIMEOUT", "3000"))
workers = int(os.environ.get("MIHOMO_AUTO_PARALLEL", "8"))
kw = (sys.argv[1] if len(sys.argv) > 1 else "").lower()
nodes = json.load(sys.stdin).get("all", [])
targets = [n for n in nodes if not kw or kw in n.lower()]
if not targets:
    sys.exit(0)

probe = urllib.parse.quote("http://www.gstatic.com/generate_204", safe="")
url_tpl = api + "/proxies/{name}/delay?url=" + probe + "&timeout=" + str(timeout_ms)

def test(name):
    req = url_tpl.format(name=urllib.parse.quote(name, safe=""))
    try:
        with urllib.request.urlopen(req, timeout=timeout_ms / 1000.0 + 2) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        delay = data.get("delay")
        if isinstance(delay, (int, float)):
            return (int(delay), name)
    except Exception:
        pass
    return None

results = []
with ThreadPoolExecutor(max_workers=workers) as pool:
    for item in pool.map(test, targets):
        if item is not None:
            results.append(item)
if not results:
    sys.exit(0)
results.sort(key=lambda x: (x[0], x[1]))
print("{}\t{}".format(results[0][0], results[0][1]))
' "$keyword" <<<"$json")" || return 1
  if [[ -z "$best" ]]; then
    printf '没有找到匹配且可连通的节点（关键字=%s，超时=%sms）\n' "${keyword:-全部}" "$timeout" >&2
    return 1
  fi
  IFS=$'\t' read -r delay name <<<"$best"
  printf '自动选中: %s（延迟 %sms，关键字=%s）\n' "$name" "$delay" "${keyword:-全部}"
  proxy_use "$name"
}

_mihomo_fetch_config() {
  local url="$1" dest="$2" raw="${2}.raw"
  if ! curl -fsSL --http1.1 --retry 3 --retry-all-errors \
      --max-time "${MIHOMO_FETCH_TIMEOUT:-40}" -o "$raw" "$url"; then
    printf '下载配置失败: %s\n' "$url" >&2
    rm -f "$raw"
    return 1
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
    printf '配置内容无法识别（既不是明文 YAML，也不是 base64/gzip 订阅）\n' >&2
    rm -f "$raw" "$dest"
    return 1
  fi
  rm -f "$raw"
}

proxy_import() {
  local url="${1:-}"
  if [[ -z "$url" ]]; then
    printf '用法: proxy import <订阅链接>\n' >&2
    return 2
  fi
  command -v curl >/dev/null 2>&1 || { printf '缺少 curl\n' >&2; return 1; }
  local tmp
  tmp="$MIHOMO_HOME/config.yaml.import.$$"
  _mihomo_fetch_config "$url" "$tmp" || return 1
  if ! "$MIHOMO_BIN" -t -d "$MIHOMO_HOME" -f "$tmp"; then
    printf '新配置校验失败，原配置未改动\n' >&2
    rm -f "$tmp"
    return 1
  fi
  if [[ -f "$MIHOMO_HOME/config.yaml" ]]; then
    cp -p "$MIHOMO_HOME/config.yaml" "$MIHOMO_HOME/config.yaml.bak.$(date +%Y%m%d%H%M%S)"
  fi
  mv "$tmp" "$MIHOMO_HOME/config.yaml"
  chmod 600 "$MIHOMO_HOME/config.yaml"
  printf '%s\n' "$url" > "$MIHOMO_HOME/subscription.url"
  chmod 600 "$MIHOMO_HOME/subscription.url"
  printf '配置已导入: %s\n' "$MIHOMO_HOME/config.yaml"
  if _mihomo_alive; then
    _mihomo_daemon_stop
    _mihomo_daemon_start
    printf 'mihomo 已重启以加载新配置\n'
  fi
}

proxy_update() {
  local url_file="$MIHOMO_HOME/subscription.url"
  if [[ ! -f "$url_file" ]]; then
    printf '尚未保存订阅链接，请先执行: proxy import <订阅链接>\n' >&2
    return 1
  fi
  local url
  url="$(cat "$url_file")"
  [[ -n "$url" ]] || { printf '订阅链接为空，请重新执行 proxy import\n' >&2; return 1; }
  proxy_import "$url"
}

proxy_ip() {
  printf '经代理出口 IP: '
  curl -sS --max-time 8 -x "$MIHOMO_HTTP" https://api.ipify.org 2>/dev/null || printf '获取失败'
  printf '\n'
  printf '本机直连 IP:   '
  curl -sS --max-time 8 --noproxy '*' https://api.ipify.org 2>/dev/null || printf '直连不可用'
  printf '\n'
}

proxy_conns() {
  if ! _mihomo_alive; then
    printf 'mihomo 未运行，请先执行 proxy on\n' >&2
    return 1
  fi
  local json
  json="$(_mihomo_api_get /connections)" || return 1
  printf '%s' "$json" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
cs = data.get("connections", [])
if not cs:
    print("当前没有活动连接")
    sys.exit()
for c in cs:
    m = c.get("metadata", {})
    host = m.get("host") or m.get("destinationIP") or "-"
    print("{host} | 规则={rule} | 节点={node}".format(
        host=host, rule=c.get("rule"), node=(c.get("chains") or ["-"])[0]))
'
}

proxy() {
  case "${1:-status}" in
    on|start)      proxy_on ;;
    off|stop)      proxy_off ;;
    restart)       proxy_restart ;;
    status)        proxy_status ;;
    node|current)  proxy_node ;;
    test)          proxy_test ;;
    ip)            proxy_ip ;;
    conns|conn)    proxy_conns ;;
    nodes|list)    proxy_nodes ;;
    use|select)    proxy_use "${2:-}" ;;
    delay|latency) proxy_delay "${2:-}" ;;
    auto|best)     proxy_auto "${2:-}" ;;
    import|sub)    proxy_import "${2:-}" ;;
    update|reload) proxy_update ;;
    *)
      printf '用法: proxy {on|off|restart|status|node|test|ip|conns|nodes|use <序号|名称>|delay [名称]|auto [关键字]|import <链接>|update}\n' >&2
      return 2
      ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  if [[ "${1:-}" == "on" || "${1:-}" == "start" ]]; then
    _mihomo_daemon_start
    printf '若要在当前终端同时使用代理，请执行: source %s; proxy on\n' "$0"
  else
    proxy "$@"
  fi
fi
