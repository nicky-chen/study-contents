# 句芒智元 Windows 一键安装 / 升级（PowerShell）
#   irm https://nicky-chin.cn/gromang/install.ps1 | iex
#
# 做的事：读 updater.json 取最新版 → 下载 x64 安装包 → 静默安装（NSIS /S）。
# 已装版本不低于官网版本时不动（防降级）；用户数据在 %USERPROFILE%\.gromang，不受影响。
# 注：Windows 没有 dmg 那套隔离问题；SmartScreen 拦截时点「更多信息 → 仍要运行」。
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Updater = 'https://nicky-chin.cn/gromang/updater.json'
$AppName = '句芒智元'

function Fail($msg) { Write-Host "✗ $msg" -ForegroundColor Red; exit 1 }

if ($env:OS -ne 'Windows_NT') { Fail '此脚本仅用于 Windows；macOS 请用 install.sh。' }

# ---- 1. 读更新源 ----
Write-Host "→ 读取更新源 $Updater"
try { $json = Invoke-RestMethod -Uri $Updater -TimeoutSec 30 } catch { Fail "读不到 updater.json：$($_.Exception.Message)" }
$version = $json.version
$url = $json.platforms.'windows-x86_64'.url
if (-not $version -or -not $url) { Fail 'updater.json 缺 version 或 windows-x86_64.url。' }
Write-Host "  最新版本 v$version"

# ---- 2. 防降级：读已装版本（注册表卸载项）----
$installed = $null
$uninstallKeys = @(
  'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
foreach ($k in $uninstallKeys) {
  $hit = Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $AppName } | Select-Object -First 1
  if ($hit) { $installed = $hit.DisplayVersion; break }
}
if ($installed) {
  $a = [version]($installed -replace '[^0-9\.]', '')
  $b = [version]($version -replace '[^0-9\.]', '')
  if ($a -ge $b) { Write-Host "✓ 本机已装 v$installed，不低于官网 v$version，无需安装。" -ForegroundColor Green; exit 0 }
  Write-Host "  本机 v$installed → 升级到 v$version"
}

# ---- 3. 下载 + 静默安装 ----
$exe = Join-Path $env:TEMP 'gromang-setup.exe'
Write-Host "→ 下载 $([IO.Path]::GetFileName($url))"
try { Invoke-WebRequest -Uri $url -OutFile $exe -UseBasicParsing } catch { Fail "下载失败：$($_.Exception.Message)" }

Write-Host "→ 静默安装（NSIS /S）"
try {
  $p = Start-Process -FilePath $exe -ArgumentList '/S' -Wait -PassThru
  if ($p.ExitCode -ne 0) { Fail "安装程序退出码 $($p.ExitCode)" }
} catch { Fail "安装失败：$($_.Exception.Message)" } finally {
  Remove-Item $exe -ErrorAction SilentlyContinue
}

Write-Host "✓ 已安装 $AppName v$version，可从开始菜单打开。" -ForegroundColor Green
