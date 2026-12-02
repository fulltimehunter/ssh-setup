# 一键脚本: 拉取 GitHub 公钥 + Certd 专用公钥 -> 启用密钥登录 -> 关闭密码登录
# 托管位置: GitHub 仓库 ssh-setup (setup.sh 与 certd.pub 放在同一仓库根目录)
#
#
# 阶段1(只加密钥, 不关密码):
curl -fsSL https://raw.githubusercontent.com/fulltimehunter/ssh-setup/main/setup.sh | bash -s -- add
# 阶段2(确认 Certd 已改用私钥且测试通过后, 关闭密码登录):
curl -fsSL https://raw.githubusercontent.com/fulltimehunter/ssh-setup/main/setup.sh | bash -s -- close
# 不带参数直接运行 = add + close 一次做完(适用于没有 Certd 依赖的机器)
#
# 恢复方法(服务商后台 VNC/救援控制台):
rm /etc/ssh/sshd_config.d/00-key-only.conf && systemctl restart ssh
