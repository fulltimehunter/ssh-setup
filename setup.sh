#!/usr/bin/env bash
# ============================================================
# 一键脚本: 拉取 GitHub 公钥 + Certd 专用公钥 -> 启用密钥登录 -> 关闭密码登录
# 托管位置: GitHub 仓库 ssh-setup (setup.sh 与 certd.pub 放在同一仓库根目录)
#
#
# 阶段1(只加密钥, 不关密码):
# curl -fsSL https://raw.githubusercontent.com/<用户名>/ssh-setup/main/setup.sh | bash -s -- add
# 阶段2(确认 Certd 已改用私钥且测试通过后, 关闭密码登录):
# curl -fsSL https://raw.githubusercontent.com/<用户名>/ssh-setup/main/setup.sh | bash -s -- close
# 不带参数直接运行 = add + close 一次做完(适用于没有 Certd 依赖的机器)
#
# 恢复方法(服务商后台 VNC/救援控制台):
# rm /etc/ssh/sshd_config.d/00-key-only.conf && systemctl restart ssh
# ============================================================
GITHUB_USER="fulltimehunter"
# Certd 专用公钥文件, 与本脚本同仓库; 没有 Certd 的可以把这一行留空
CERTD_PUB_URL="https://raw.githubusercontent.com/${GITHUB_USER}/ssh-setup/main/certd.pub"

set -euo pipefail
MODE="${1:-all}" # add | close | all

[ "$(id -u)" -eq 0 ] || { echo "ERROR: 请用 root 运行"; exit 1;}
[ "$GITHUB_USER" != "YOUR_GITHUB_USERNAME" ] || { echo "ERROR: 请先把脚本里的 GITHUB_USER 改成你的 GitHub 用户名"; exit 1;}

add_keys() {
echo "==> 从 GitHub 拉取个人公钥: https://github.com/${GITHUB_USER}.keys"
local tmp; tmp="$(mktemp)"; trap 'rm -f "$tmp"' RETURN
if ! curl -fsSL "https://github.com/${GITHUB_USER}.keys" -o "$tmp" || ! grep -qE '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-)' "$tmp"; then
echo "    github.com 的 .keys 拉取失败, 改从仓库 personal.pub 拉取个人公钥"
curl -fsSL "https://raw.githubusercontent.com/${GITHUB_USER}/ssh-setup/main/personal.pub" -o "$tmp" || { echo "ERROR: 两个来源都没拉到个人公钥, 已中止, 未做任何修改"; exit 1;}
grep -qE '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-)' "$tmp" || { echo "ERROR: personal.pub 里没有合法公钥, 已中止, 未做任何修改"; exit 1;}
fi

mkdir -p ~/.ssh; chmod 700 ~/.ssh
touch ~/.ssh/authorized_keys; chmod 600 ~/.ssh/authorized_keys
while IFS= read -r key; do
[ -n "$key" ] || continue
grep -qxF "$key" ~/.ssh/authorized_keys || echo "$key" >> ~/.ssh/authorized_keys
done < "$tmp"
echo " 个人公钥已写入"

if [ -n "${CERTD_PUB_URL}" ]; then
echo "==> 拉取 Certd 专用公钥: ${CERTD_PUB_URL}"
local ctmp; ctmp="$(mktemp)"
if curl -fsSL "$CERTD_PUB_URL" -o "$ctmp" && grep -qE '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-)' "$ctmp"; then
while IFS= read -r key; do
[ -n "$key" ] || continue
grep -qxF "$key" ~/.ssh/authorized_keys || echo "$key" >> ~/.ssh/authorized_keys
done < "$ctmp"
echo " Certd 公钥已写入"
else
echo " (未拉到 certd.pub, 跳过; 如果这台机器要被 Certd 部署证书, 请先把 certd.pub 放进仓库)"
fi
rm -f "$ctmp"
fi
# 家目录组可写/全局可写时 sshd 会因 StrictModes 拒绝密钥登录
chmod go-w ~ || true
}

close_password() {
echo "==> 备份 sshd 配置并关闭密码登录"
cp -a /etc/ssh/sshd_config "/etc/ssh/sshd_config.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true
mkdir -p /etc/ssh/sshd_config.d
# 必须用 00- 前缀: sshd 对多数选项取读到的值, 00 排在云厂商 50-cloud-init.conf 前面才能真正覆盖它
cat > /etc/ssh/sshd_config.d/00-key-only.conf <<'EOF'
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no
PermitRootLogin prohibit-password
EOF
sshd -t
if sshd -T 2>/dev/null | grep -qi '^passwordauthentication yes'; then
echo "ERROR: 生效配置里密码登录仍为 yes(可能被其他配置覆盖), 已回滚"
rm -f /etc/ssh/sshd_config.d/00-key-only.conf
exit 1
fi
systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null || rc-service sshd restart 2>/dev/null || service sshd restart 2>/dev/null || service ssh restart
echo "完成 ✅ 密码登录已关闭, 只能用密钥登录(含 Certd 的专用密钥)"
}

case "$MODE" in
add) add_keys; echo "阶段1完成: 密钥已添加, 密码登录。请去 Certd 把授权改成私钥并测试, 通过后再跑阶段2";;
close) close_password;;
all) add_keys; close_password;;
*) echo "用法: bash setup.sh [add|close] (不带参数=全部)"; exit 1;;
esac
