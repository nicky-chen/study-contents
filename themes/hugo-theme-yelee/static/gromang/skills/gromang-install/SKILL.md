---
name: gromang-install
description: 在 macOS 上安装或升级「句芒智元」（Gromang）桌面应用：从 updater.json 取最新版，下载 dmg、拖入「应用程序」、执行 xattr -cr 去掉隔离属性，免去去「隐私与安全性」点「仍要打开」。也提供 Windows 静默安装命令。用户说"安装句芒智元 / 装 gromang / 升级句芒智元 / 句芒智元打不开要去安全设置处理"时使用。
---

# 安装句芒智元

目标：让用户一句话装好句芒智元，**不需要再去「系统设置 → 隐私与安全性」点「仍要打开」**。

## 1. 先看一眼版本（可选，用于告知用户）

```bash
curl -fsSL https://nicky-chin.cn/gromang/updater.json | python3 -c 'import sys,json;d=json.load(sys.stdin);print("官网最新 v"+d["version"])'
defaults read "/Applications/句芒智元.app/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "未安装"
```

**只用来告诉用户「官网 vX / 本机 vY」。** 版本号、芯片判断、dmg 地址、防降级全部由下一步的 `install.sh` 自动处理——**不要自己拼下载地址**（dmg 不在 updater.json 里，文件名按发版规则推导，手拼容易错）。

## 2. macOS：一键安装（推荐）

官方脚本已完成「读版本 → 下 dmg → 拖入 /Applications → `xattr -cr` 去隔离 → 防降级」全部步骤，直接执行：

```bash
curl -fsSL https://nicky-chin.cn/gromang/install.sh | bash
```

输出示例（版本号随 updater.json 变化）：

```
→ 读取更新源 https://nicky-chin.cn/gromang/updater.json
  最新版本 v1.0.4
  本机 v1.0.3 → 升级到 v1.0.4
→ 下载 句芒智元_1.0.4_aarch64.dmg
→ 挂载镜像
→ 安装到 /Applications/句芒智元.app
→ 去掉隔离属性
✓ 已安装 /Applications/句芒智元.app（v1.0.4），可直接打开，无需去「隐私与安全性」放行。
  启动：open -a "句芒智元"
```

未安装时没有「本机 vX →」这一行；已装版本不低于官网时打印「无需安装」并退出，不会降级。装完顺手启动：

```bash
open -a "句芒智元"
```

### 为什么不用再去「隐私与安全性」

dmg 从**浏览器**下载会带 `com.apple.quarantine` 隔离属性，未公证的应用首次打开被 Gatekeeper 拦下、要去安全设置点「仍要打开」。脚本用 `curl` 下载（不带隔离属性）并在安装后执行 `xattr -cr` 递归清理，首次双击直接打开。

### 脚本不可用时（备用）

若用户环境禁止 `curl | bash`（某些安全策略会拦管道执行），先下载再运行，脚本内容完全相同：

```bash
curl -fsSL -o /tmp/gromang-install.sh https://nicky-chin.cn/gromang/install.sh
bash /tmp/gromang-install.sh
rm -f /tmp/gromang-install.sh
```

**不要手写安装步骤**：版本号、dmg 文件名、下载目录全部由脚本从 updater.json 推导，手填容易错（dmg 不在 updater.json 里，文件名是「句芒智元_版本号_芯片.dmg」这种发版规则）。

## 3. Windows：静默安装

安装包是 NSIS 制作的 `…_x64-setup-x86_64.exe`，地址从 updater.json 的 `platforms.windows-x86_64.url` 取：

```powershell
# PowerShell
$url = (Invoke-RestMethod "https://nicky-chin.cn/gromang/updater.json").platforms.'windows-x86_64'.url
$exe = "$env:TEMP\gromang-setup.exe"
Invoke-WebRequest -Uri $url -OutFile $exe
Start-Process -FilePath $exe -ArgumentList "/S" -Wait   # /S = 静默安装
Remove-Item $exe
```

Windows 没有 dmg 那套隔离问题；若 SmartScreen 拦截，点「更多信息 → 仍要运行」即可（这是系统对未签名程序的固定流程，脚本无法绕过）。

## 4. 升级 / 重装

同一脚本重跑即可：会先退出运行中的旧版、删掉 `/Applications/句芒智元.app` 再拷新版，用户数据在 `~/.gromang` 与 `~/Library/Application Support/gromang/`，不受影响。

## 5. 常见问题

- **`hdiutil attach` 挂不上**：dmg 没下完整，检查 `curl` 是否报错；或手动 `hdiutil attach` 看报错。
- **`xattr: No such xattr`**：说明镜像里本来就没隔离属性（非浏览器下载），无碍，继续。
- **装完打开仍提示「已损坏」**：极少数情况隔离属性在子文件上，`xattr -cr` 已递归处理；若仍提示，再执行一次 `xattr -cr "/Applications/句芒智元.app"` 后重新打开。
- **想验证安装结果**：`defaults read "/Applications/句芒智元.app/Contents/Info.plist" CFBundleShortVersionString` 应与 `version` 一致。
