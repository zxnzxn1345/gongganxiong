#!/usr/bin/env bash
# 共感熊服务器加 https(给 Orbis 这类只认 https 的 AI 用)。先装好 install.sh 再跑这个。
# 用法：curl -fsSL <本文件地址> -o https.sh && sudo bash https.sh
# 需要：腾讯云安全组放行 TCP 80 和 443。证书由 Caddy 自动申请(Let's Encrypt)，域名用 sslip.io(按 IP 自动解析，不用买域名)。
set -e
[ "$(id -u)" = 0 ] || { echo "请用 sudo bash https.sh 运行"; exit 1; }
PORT=${PORT:-18001}
IP=$(curl -s -4 --max-time 8 ifconfig.me || curl -s -4 --max-time 8 ip.sb)
[ -n "$IP" ] || { echo "拿不到公网 IP，网络不通？"; exit 1; }
DOMAIN=${DOMAIN:-$(echo "$IP" | tr . -).sslip.io}

echo "== 1/4 检查熊服务在不在"
curl -s --max-time 5 "http://127.0.0.1:$PORT/health" | grep -q '"ok"' || { echo "熊服务没在跑，先装 install.sh"; exit 1; }

echo "== 2/4 装 Caddy"
if ! command -v caddy >/dev/null; then
  apt-get update -y
  if ! apt-get install -y caddy; then
    apt-get install -y debian-keyring debian-archive-keyring apt-transport-https curl gnupg
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' > /etc/apt/sources.list.d/caddy-stable.list
    apt-get update -y
    apt-get install -y caddy
  fi
fi

echo "== 3/4 配置 $DOMAIN"
cat > /etc/caddy/Caddyfile <<EOF
$DOMAIN {
	reverse_proxy 127.0.0.1:$PORT
}
EOF
if command -v ufw >/dev/null && ufw status | grep -q active; then ufw allow 80/tcp; ufw allow 443/tcp; fi
systemctl enable caddy >/dev/null 2>&1 || true
systemctl restart caddy

echo "== 4/4 等证书(最多一分钟)"
OK=""
for i in $(seq 1 12); do
  sleep 5
  if curl -s --max-time 8 "https://$DOMAIN/health" | grep -q '"ok"'; then OK=1; break; fi
done
echo
if [ -n "$OK" ]; then
  echo "================ https 好了，下面这行发给囡囡 ================"
  echo "AI 的 MCP 地址(https)：  https://$DOMAIN/mcp"
  echo "MCP 口令不变，还是装 install.sh 时打印的那个"
else
  echo "证书还没拿到。多半是腾讯云安全组没放行 80 和 443，放行后再跑一次本命令。"
  echo "看日志： journalctl -u caddy --no-pager -n 30"
fi
