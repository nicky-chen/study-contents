#!/bin/bash
# 句芒智元 macOS 一键安装 / 升级
#   curl -fsSL https://nicky-chin.cn/gromang/install.sh | bash
#
# 做的事：读 updater.json 取最新版 → 按芯片下 dmg → 拖入 /Applications
#         → xattr -cr 去掉隔离属性（免 去「隐私与安全性」点「仍要打开」）
# 已装版本不低于官网版本时不动（防降级）；用户数据在 ~/.gromang，不受影响。
# 配套 SKILL.md 在 skills/gromang-install/，供 AI agent 按技能调用。
set -euo pipefail

UPDATER="https://nicky-chin.cn/gromang/updater.json"
APP="/Applications/句芒智元.app"

say() { printf '%s\n' "$*"; }
die() { printf '✗ %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "此脚本仅用于 macOS；Windows 请下载 .exe 双击安装。"
for t in curl hdiutil xattr python3; do
  command -v "$t" >/dev/null || die "缺少 ${t}，无法继续。"
done

# ---- 1. 读更新源 ----
say "→ 读取更新源 $UPDATER"
JSON="$(curl -fsSL --max-time 30 "$UPDATER" 2>/dev/null)" || die "读不到 updater.json（网络或站点问题）。"
VERSION="$(printf '%s' "$JSON" | python3 -c 'import sys,json;print(json.load(sys.stdin)["version"])')" || die "updater.json 格式异常。"
ARM_URL="$(printf '%s' "$JSON" | python3 -c 'import sys,json;print(json.load(sys.stdin)["platforms"]["darwin-aarch64"]["url"])')" || die "updater.json 缺 darwin-aarch64。"
BASE="${ARM_URL%/*}/"
say "  最新版本 v$VERSION"

# ---- 2. 芯片 ----
case "$(uname -m)" in
  arm64)  A=aarch64 ;;
  x86_64) A=x86_64 ;;
  *) die "不认识的架构 $(uname -m)" ;;
esac

# ---- 3. 防降级 ----
INSTALLED="$(defaults read "$APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || true)"
if [ -n "$INSTALLED" ] && python3 - "$INSTALLED" "$VERSION" <<'PY'
import sys
a, b = (tuple(map(int, v.split('.'))) for v in sys.argv[1:3])
sys.exit(0 if a >= b else 1)
PY
then
  say "✓ 本机已装 v${INSTALLED}，不低于官网 v${VERSION}，无需安装。"
  exit 0
fi
[ -n "$INSTALLED" ] && say "  本机 v${INSTALLED} → 升级到 v${VERSION}"

# ---- 4. 下载 ----
DMG_NAME="句芒智元_${VERSION}_${A}.dmg"
URL="${BASE}$(python3 -c 'import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))' "$DMG_NAME")"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
say "→ 下载 $DMG_NAME"
curl -fL --progress-bar -o "$TMP/app.dmg" "$URL" || die "下载失败：$URL"

# ---- 5. 挂载 → 拷贝 ----
say "→ 挂载镜像"
MOUNT="$(hdiutil attach -nobrowse -readonly "$TMP/app.dmg" 2>&1 | awk -F'\t' '/\/Volumes\//{print $NF}' | tail -1)"
[ -n "$MOUNT" ] || die "dmg 挂载失败（文件可能没下完整）。"
trap 'hdiutil detach "$MOUNT" -quiet 2>/dev/null || true; rm -rf "$TMP"' EXIT
APP_SRC="$(find "$MOUNT" -maxdepth 1 -name '*.app' | head -1)"
[ -n "$APP_SRC" ] || die "镜像里没找到 .app"

say "→ 安装到 $APP"
if [ -d "$APP" ]; then
  osascript -e 'tell application "句芒智元" to quit' >/dev/null 2>&1 || true
  sleep 1
  rm -rf "$APP"
fi
cp -R "$APP_SRC" "$APP"

# ---- 6. 去隔离（关键）----
say "→ 去掉隔离属性"
xattr -cr "$APP" 2>/dev/null || true

# ---- 7. 收尾 ----
hdiutil detach "$MOUNT" -quiet 2>/dev/null || true
trap - EXIT
GOT="$(defaults read "$APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo '?')"
say "✓ 已安装 ${APP}（v${GOT}），可直接打开，无需去「隐私与安全性」放行。"
say "  启动：open -a \"句芒智元\""
say "  想让 AI 以后一句话装/升级：把 https://nicky-chin.cn/gromang/skills/gromang-install 装成技能即可"
