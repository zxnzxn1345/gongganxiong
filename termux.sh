#!/data/data/com.termux/files/usr/bin/bash
# 共感熊 · 手机这一半(在安卓 Termux 里跑)
# 作用：手机主动连到你的服务器，让服务器能敲到手机上 Orbis 的触摸哨兵(本机 8081)。
#       熊被抱满 5 秒 → 服务器 → 这条隧道 → Orbis 弹通知卡。
# 用法(Termux 里粘)：
#   curl -fsSL https://cdn.jsdelivr.net/gh/zxnzxn1345/gongganxiong@main/termux.sh -o termux.sh && bash termux.sh 你的服务器IP
set -e
VPS="$1"
[ -n "$VPS" ] || { echo "用法： bash termux.sh 你的服务器IP"; exit 1; }

echo "== 1/3 装 ssh"
command -v ssh >/dev/null || pkg install -y openssh
mkdir -p ~/.ssh
[ -f ~/.ssh/bear_key ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/bear_key -C bear-phone -q

echo "== 2/3 写隧道脚本(断了 5 秒后自己重连)"
cat > ~/bear_tunnel.sh <<EOF
#!/data/data/com.termux/files/usr/bin/bash
termux-wake-lock 2>/dev/null || true
while true; do
  ssh -N -i ~/.ssh/bear_key -R 2222:127.0.0.1:8081 \\
      -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes \\
      -o StrictHostKeyChecking=accept-new beartunnel@$VPS
  echo "\$(date '+%m-%d %H:%M:%S') 隧道断了，5 秒后重连" >> ~/bear_tunnel.log
  sleep 5
done
EOF
chmod +x ~/bear_tunnel.sh
# 装了 Termux:Boot 的话开机自动起
mkdir -p ~/.termux/boot
printf '#!/data/data/com.termux/files/usr/bin/bash\nnohup ~/bear_tunnel.sh >/dev/null 2>&1 &\n' > ~/.termux/boot/bear_tunnel
chmod +x ~/.termux/boot/bear_tunnel

echo "== 3/3 启动"
pkill -f bear_tunnel.sh 2>/dev/null || true
nohup ~/bear_tunnel.sh >/dev/null 2>&1 &

echo
echo "================ 手机这边好了 ================"
echo "把下面这一整行(ssh-ed25519 开头)复制下来，到服务器上跑 link.sh 时粘进去："
echo
cat ~/.ssh/bear_key.pub
echo
echo "还要做两件事，不然手机一锁屏隧道就被杀："
echo "  1. 手机设置 → 应用 → Termux → 电池 → 选「无限制/不优化」"
echo "  2. 下拉通知栏里 Termux 那条点「Acquire wakelock」(脚本已经帮你点过一次)"
echo "以后手机重启：打开 Termux 粘  nohup ~/bear_tunnel.sh >/dev/null 2>&1 &  (装了 Termux:Boot 就不用)"
