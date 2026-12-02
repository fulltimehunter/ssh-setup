# ssh-setup

一键脚本：从 GitHub 拉取个人公钥 + Certd 专用公钥，写入 VPS 的 `authorized_keys`，启用密钥登录，并可关闭密码登录。

已有的密钥不会被覆盖，脚本只做去重追加（多把钥匙共存）。

## 前提

- 以 `root` 身份在 VPS 上运行
- 个人公钥已添加到 GitHub（可通过 https://github.com/fulltimehunter.keys 访问）
- Certd 专用公钥 `certd.pub` 已放在本仓库根目录

## 阶段 1：只添加密钥，不关密码

先跑这一步，把个人公钥和 Certd 公钥都加到机器上，密码登录保持开启，Certd 不受影响：

```bash
curl -fsSL https://raw.githubusercontent.com/fulltimehunter/ssh-setup/main/setup.sh | bash -s -- add
```

跑完后去 Certd 把各主机的授权改成私钥登录，并逐个点测试通过。

## 阶段 2：关闭密码登录

确认密钥登录和 Certd 私钥部署都正常后，再跑这一步：

```bash
curl -fsSL https://raw.githubusercontent.com/fulltimehunter/ssh-setup/main/setup.sh | bash -s -- close
```

## 一次做完（没有 Certd 依赖的机器）

不需要分阶段的机器，直接跑这一行即可（添加密钥 + 关闭密码登录）：

```bash
curl -fsSL https://raw.githubusercontent.com/fulltimehunter/ssh-setup/main/setup.sh | bash
```

## 恢复密码登录

如果出问题，在服务商后台用 VNC / 救援控制台登录后执行：

```bash
rm /etc/ssh/sshd_config.d/00-key-only.conf && systemctl restart ssh
```

Debian / Ubuntu 的服务名是 `ssh`，CentOS / RHEL 系是 `sshd`，上面命令不生效时换成：

```bash
rm /etc/ssh/sshd_config.d/00-key-only.conf && systemctl restart sshd
```

## 说明

- 脚本在拉不到合法公钥时会直接中止，不会继续关闭密码登录
- 关闭密码前会自动备份 `sshd_config`，并用 `sshd -T` 校验生效配置
- 想撤销某把钥匙的权限，删掉该机 `~/.ssh/authorized_keys` 里对应的那一行即可
