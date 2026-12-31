#Requires -RunAsAdministrator
<#
Karl Remote 被控端一键部署脚本(Tailscale + RustDesk)
用法:管理员 PowerShell 中执行  .\setup-controlled-pc.ps1 [-Password 访问密码]
说明:密码也可运行后交互输入;密码仅用于本机配置,不会写入任何文件。
#>
param([string]$Password)

$ErrorActionPreference = "Stop"
function Step($m) { Write-Host ""; Write-Host "==== $m ====" -ForegroundColor Cyan }

if (-not $Password) { $Password = Read-Host "输入 RustDesk 访问密码(>=8位,与Windows密码无关)" }
if ($Password.Length -lt 8) { throw "密码太短(需>=8位)" }

# 1. Tailscale
Step "1/6 Tailscale"
$tsCli = "C:\Program Files\Tailscale\tailscale.exe"
if (-not (Test-Path $tsCli)) {
    winget install --id Tailscale.Tailscale -s winget --accept-package-agreements --accept-source-agreements
}
$ip = $null
for ($i = 0; $i -lt 60; $i++) {
    $ip = (& $tsCli ip -4 2>$null | Select-Object -First 1)
    if ($ip -and $ip -match "^100\.") { break }
    if ($i -eq 0) {
        Write-Host "Tailscale 未连接,正在打开登录界面,请在浏览器完成登录(账号 xiaok1203@)..."
        Start-Process "C:\Program Files\Tailscale\Tailscale.exe" -ErrorAction SilentlyContinue
    }
    Start-Sleep 10
}
if (-not ($ip -and $ip -match "^100\.")) { throw "Tailscale 登录超时:请手动登录后重新运行脚本" }
Write-Host "本机 Tailscale IP: $ip"

# 2. RustDesk
Step "2/6 RustDesk"
$rdExe = "C:\Program Files\RustDesk\RustDesk.exe"
if (-not (Test-Path $rdExe)) {
    $msi = Get-ChildItem "$PSScriptRoot\*rustdesk*.msi","$PSScriptRoot\downloads\*rustdesk*.msi","$env:TEMP\*rustdesk*.msi" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $msi) {
        Step "下载 RustDesk MSI(GitHub,可能较慢;可先手动拷贝 MSI 到脚本目录)"
        $ver = $null
        try {
            $r = Invoke-WebRequest "https://github.com/rustdesk/rustdesk/releases/latest" -MaximumRedirection 5 -UseBasicParsing -ErrorAction Stop
            if ($r.BaseResponse.RequestMessage.RequestUri.AbsolutePath -match "/tag/([^/]+)") { $ver = $Matches[1] }
        } catch { Write-Host "获取版本失败,回退 1.5.5" }
        if (-not $ver) { $ver = "1.5.5" }
        $msiPath = Join-Path $env:TEMP "rustdesk-$ver-x86_64.msi"
        Invoke-WebRequest "https://github.com/rustdesk/rustdesk/releases/download/$ver/rustdesk-$ver-x86_64.msi" -OutFile $msiPath -UseBasicParsing
        $msi = Get-Item $msiPath
    }
    Write-Host "安装 $($msi.Name)"
    $q = [char]34
    $p = Start-Process msiexec.exe -ArgumentList @("/i", ($q + $msi.FullName + $q), "/quiet", "/norestart") -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "MSI 安装失败,退出码 $($p.ExitCode)(需管理员运行)" }
}
Start-Sleep 5
Get-Service RustDesk | Format-Table Name, Status, StartType

# 3. RustDesk 配置
Step "3/6 访问密码与安全配置"
& $rdExe --password $Password
& $rdExe --option direct-server Y
& $rdExe --option whitelist "100.64.0.0/10"
& $rdExe --option verification-method use-permanent-password
$rdId = (& $rdExe --get-id | Select-Object -First 1)
Write-Host "RustDesk ID: $rdId"

# 4. 电源
Step "4/6 电源(接通电源不睡眠)"
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 20

# 5. 防火墙收紧(安装器默认 Any 入站,必须限制到 tailnet)
Step "5/6 防火墙仅允许 tailnet"
$rule = Get-NetFirewallRule -DisplayName "RustDesk Service" -Direction Inbound -ErrorAction SilentlyContinue
if ($rule) { $rule | Set-NetFirewallRule -RemoteAddress "100.64.0.0-100.127.255.255"; Write-Host "已收紧 RustDesk 入站规则" }
else { Write-Host "警告:未找到 RustDesk Service 入站规则,请手动检查防火墙" -ForegroundColor Yellow }

# 6. 汇总
Step "6/6 完成"
$log = "C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\log\server\RustDesk_rCURRENT.log"
$pwdOk = $false
if (Test-Path $log) { $pwdOk = [bool](Get-Content $log -ErrorAction SilentlyContinue | Select-String "permanent-password updated" -Quiet) }
Write-Host ""
Write-Host "部署完成,手机 RustDesk 地址簿添加下面的 IP 即可连接:"
Write-Host "  Tailscale IP : $ip"
Write-Host "  RustDesk ID  : $rdId"
if ($pwdOk) { Write-Host "  访问密码状态 : 已确认生效(permanent-password updated)" }
else { Write-Host "  访问密码状态 : 未在服务日志确认,请打开 RustDesk 界面检查或重跑 --password" -ForegroundColor Yellow }

