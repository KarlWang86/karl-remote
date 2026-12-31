# Karl Remote 实施进度

> 配套文档:README.md(方案)
> 最后更新:2026-12-31(会话 2,被控端部署完成;手机已连通;新增新机安装说明+一键脚本)
> 恢复方法:从「下一步」继续,先跑「状态自检」命令确认现状。

---

## 状态总览

| 步骤 | 状态 | 说明 |
|---|---|---|
| 0. 环境探测 | ✅ | Windows 11,shell=pwsh,无 git 仓库(暂不建) |
| 1. 安装 Tailscale(被控端) | ✅ | winget v1.106.6,MSI 哈希已验证 |
| 2. Tailscale 登录/组网 | ✅ | 本机 IP **100.70.74.27**,主机名 y,账号 xiaok1203@,手机等设备已加入 |
| 3. 安装 RustDesk(被控端) | ✅ | 官方 GitHub MSI **v1.5.5**,签名验证(Purslane),UAC 提权安装 |
| 4. RustDesk 服务模式 | ✅ | Running / Automatic / **LocalSystem**(`RustDesk.exe --service`) |
| 5. 访问密码 | ✅ | `--password` 成功,服务日志 `permanent-password updated`;verification-method=use-permanent-password |
| 6. 直接 IP 访问 | ✅ | `--option direct-server Y` 已读回确认 |
| 7. IP 白名单 | ✅ | `--option whitelist 100.64.0.0/10` 已读回确认 |
| 8. 电源(接通电源) | ✅ | 睡眠=0(从不)、休眠=0、屏幕=20min |
| 9. 防火墙 | ✅ | RustDesk 入站规则 RemoteAddress 收紧为 100.64.0.0-100.127.255.255(本机有公网 IPv6,原规则为 Any,已修) |
| 10. 手机主控端 | ✅ | 手机已成功连接本机(用户 2026-12-31 确认);连接日志细节复核未做(审批超时),可选 |
| 11. 验收清单(README §5.3) | 🔜 待用户 | 结果回填本文件 |

## 交付文件

- README.md — 方案
- PROGRESS.md — 本文件
- 安装说明.md — 新被控端安装文档(脚本路线 + 手动路线 + 验收 + 常见问题)
- setup-controlled-pc.ps1 — 新被控端一键部署脚本(管理员运行;语法已校验)
- downloads\rustdesk-1.5.5-x86_64.msi — 安装包存档(拷到离线新机可用)

## 关键事实(续接用)

- 被控端 Tailscale IP:**100.70.74.27**(IPv6 fd7a:115c:a1e0::1947:4a1c),主机名 `y`,账号 `xiaok1203@`
- RustDesk 设备 ID:**398716547**(直连模式用 IP,ID 备用)
- 访问密码:用户已设定(11 位,含字母;不记录于此文件;遗忘时重装或 GUI 重设)
- 服务配置目录:`C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\`(config=RustDesk.toml/RustDesk2.toml,log\server)
- 服务监听:TCP :::21118;防火墙入站仅 tailnet 段
- 安装包存档:`downloads\rustdesk-1.5.5-x86_64.msi`(26,865,664 字节,签名有效)
- 服务日志有 `register_pk of rs-ny ... key not confirmed`:公共 ID 服务器注册不通,**直连 IP 模式不受影响**,无需处理

## 下一步:手机主控端(用户手动)

1. 手机装 **Tailscale**,登录同一账号(xiaok1203@),确认能列出设备 `y`。
2. 手机装 **RustDesk**(Google Play / GitHub rustdesk-1.5.5-x86_64-signed.apk)。
3. 地址簿/新建连接 → 地址填 `100.70.74.27` → 连接 → 输入访问密码 → 勾选记住。
4. 首次连接**核对设备指纹**(README §5.2)后永久信任。
5. 按 README §5.3 逐项验收(重点:锁屏输入 PIN、UAC 可点、重启免登录直连)。

## 状态自检(恢复时先跑)

```powershell
& 'C:\Program Files\Tailscale\tailscale.exe' status   # 期望:已登录,100.70.74.27
Get-Service RustDesk                                   # 期望:Running / Automatic(需提权)
& 'C:\Program Files\RustDesk\RustDesk.exe' --get-id    # 期望:398716547
# 选项校验(需管理员 RunAs 重定向):
#   RustDesk.exe --option direct-server   -> Y
#   RustDesk.exe --option whitelist       -> 100.64.0.0/10
#   RustDesk.exe --option verification-method -> use-permanent-password
```

## 踩坑记录(勿重复踩)

- **沙箱内 winget.exe 无法启动**(WindowsApps 别名被拦):所有 winget 调用需提权。
- **winget 首次用会卡 msstore 协议**:加 `--accept-source-agreements`;Tailscale 走 `-s winget` 成功。
- **winget 源里没有 RustDesk 包**(search/show/install 均"找不到"):改从 GitHub Releases 下载官方 MSI。
- **GitHub API 匿名限流(403)**:用 `releases/latest` 重定向拿版本号(1.5.5),`expanded_assets/<tag>` 列资产;raw.githubusercontent 与 jsDelivr 均 404(网络拦截),放弃读源码改用文档+实证。
- **github.com 直连 TLS 偶发失败、ghproxy 镜像 SSL 报错**:重试直连即可;下载约 1MB/30s,轮询文件大小判断进度。
- **MSI 非提权安装报 1603**:用 `Start-Process msiexec -Verb RunAs`(UAC)成功。
- **服务配置不在 systemprofile**:Windows 服务模式的 RustDesk 配置/日志在 `C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\`(需管理员才可见)。
- **`--password` 是否生效的判据**:看服务日志 `permanent-password updated`(src\ipc.rs),不要只看进程退出码。
- **`--option` 子命令**可直接读写服务侧高级设置(需管理员),比改 sqlite/toml 安全。
- **RustDesk 安装器默认创建 Any 地址的入站放行**(本机有公网 IPv6 时是暴露面):务必手动收紧 RemoteAddress;`Get-NetFirewallRule` 读 RemoteAddress 可能显示为空,用 `netsh advfirewall firewall show rule` 验证。
- **Set-NetFirewallRule 的 CIDR 写法**:`100.64.0.0/10` 设置后读回显示空,改用范围 `100.64.0.0-100.127.255.255` 明确生效。

## 变更记录

- 2026-12-31 会话1:README 方案定稿(调研产物)。
- 2026-12-31 会话2:创建本进度文件;完成步骤 0–9:Tailscale v1.106.6 组网、RustDesk v1.5.5 服务化安装、永久密码+直接IP+白名单+验证方式配置、电源不睡眠、防火墙收紧至 tailnet 段。
- 2026-12-31 会话2b:用户确认手机已连通(步骤 10 完成);应用户要求新增 安装说明.md 与 setup-controlled-pc.ps1,供第二台电脑部署。剩余:README §5.3 验收清单(锁屏/UAC/多主控/重启免登录等,需用户在手机上逐项打勾)。
