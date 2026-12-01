#!/usr/bin/env bash
# 共感熊 · 服务器这一半：把手机接进来，让熊抱满 5 秒能叫醒 Orbis。
# 先在手机 Termux 跑完 termux.sh，拿到那行 ssh-ed25519 公钥，再在服务器上：
#   curl -fsSL https://cdn.jsdelivr.net/gh/zxnzxn1345/gongganxiong@main/link.sh -o link.sh && sudo bash link.sh
set -e
[ "$(id -u)" = 0 ] || { echo "请用 sudo bash link.sh 运行"; exit 1; }
CFG=/etc/gongganxiong/config.json
[ -f $CFG ] || { echo "还没装熊服务，先跑 install.sh"; exit 1; }

echo "== 1/3 加手机的钥匙"
read -r -p "粘手机 Termux 打印的那行(ssh-ed25519 开头)，回车： " KEY
KEY=$(printf '%s' "$KEY" | tr -d '\r' | sed 's/^ *//;s/ *$//')
case "$KEY" in ssh-ed25519\ *) ;; *) echo "这行不像公钥，要 ssh-ed25519 开头"; exit 1;; esac
AK=/home/beartunnel/.ssh/authorized_keys
grep -qF "$(echo "$KEY" | awk '{print $2}')" $AK 2>/dev/null || \
  echo "restrict,port-forwarding,permitlisten=\"localhost:2222\" $KEY" >> $AK
chown beartunnel: $AK; chmod 600 $AK
echo "   加好了(这个账号只能转发 2222，登不进 shell)"

echo "== 2/3 填 Orbis 的 token"
CUR=$(python3 -c "import json;print('有' if json.load(open('$CFG')).get('orbis_token') else '')")
if [ -n "$CUR" ]; then
  read -r -p "已经填过 token 了，要换就粘新的，不换直接回车： " OT
else
  read -r -p "粘手机 Orbis 触摸哨兵的 token，回车： " OT
fi
if [ -n "$OT" ]; then
  OT="$OT" python3 - $CFG <<'PY'
import json, os, sys
p = sys.argv[1]; c = json.load(open(p))
c["orbis_token"] = os.environ["OT"].strip(); c["orbis_base"] = "http://127.0.0.1:2222"
json.dump(c, open(p, "w"), indent=2)
PY
  systemctl restart gongganxiong
fi

echo "== 3/3 试通(等手机隧道连上，最多 30 秒)"
OT=$(python3 -c "import json;print(json.load(open('$CFG'))['orbis_token'])")
for i in $(seq 1 6); do
  R=$(curl -s --noproxy '*' --max-time 5 -H "Authorization: Bearer $OT" http://127.0.0.1:2222/api/orbis/sentinels/touch/status || true)
  [ -n "$R" ] && break
  sleep 5
done
echo
if echo "$R" | grep -q -E 'unauthorized|"code": *40[13]'; then
  echo "隧道通了，但 token 不对(Orbis 回 401)。"
  echo "去手机 Orbis 触摸哨兵那页，把 token 整串重新复制(很长，别只复制一截)，再跑一次：sudo bash link.sh"
  echo "Orbis 回的： $R"
elif [ -n "$R" ]; then
  echo "================ 通了 ================"
  echo "Orbis 哨兵回的： $R"
  echo "现在抱熊满 5 秒(23:00~07:00 只记录不叫醒)，手机上应该弹通知卡。"
else
  echo "还没通。看看：手机 Termux 里 bear_tunnel 在不在跑(cat ~/bear_tunnel.log)、"
  echo "腾讯云安全组 22 端口开没开、Orbis 里触摸哨兵开没开。"
fi
