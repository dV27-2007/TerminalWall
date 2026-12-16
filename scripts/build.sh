#!/bin/bash
# Build only; never changes Login Items, wallpaper, or running applications.
set -euo pipefail
[[ $(uname -s) == Darwin ]] || { echo 'Native build requires macOS'; exit 1; }
[[ $# == 1 && -n "$1" ]] || { echo 'Usage: scripts/build.sh OUTPUT_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"; OUT="$1"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
[[ -z "$(ls -A "$OUT")" ]] || { echo 'Build output directory must be empty'; exit 2; }
export MACOSX_DEPLOYMENT_TARGET=14.0
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$OUT/.swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$OUT/.clang-cache}"
C="$SRC/Sources/Common"; D="$OUT/TerminalWall.app"; L="$OUT/TerminalWall Lock v1.app"; S="$OUT/TerminalWall v1.saver"
mkdir -p "$D/Contents/MacOS" "$L/Contents/MacOS" "$S/Contents/MacOS" "$S/Contents/Resources"
core=("$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift")
common=("${core[@]}" "$C/Shared.swift" "$C/WidgetView.swift")
xcrun swiftc -O -swift-version 5 -framework AppKit -framework CoreGraphics "${common[@]}" "$C/Docker.swift" "$C/ClassicLockView.swift" "$C/ProviderEngine.swift" "$SRC/Sources/Management/"*.swift "$SRC/Sources/Desktop/main.swift" -o "$D/Contents/MacOS/TerminalWall"
xcrun swiftc -O -swift-version 5 -framework AppKit -framework CoreGraphics "${common[@]}" "$C/Docker.swift" "$C/ProviderEngine.swift" "$SRC/Sources/Collector/Collector.swift" -o "$OUT/collector"
xcrun swiftc -O -swift-version 5 -emit-library -module-name TerminalWallLock -framework AppKit -framework ScreenSaver "${common[@]}" "$C/ClassicLockView.swift" "$SRC/Sources/ScreenSaver/Saver.swift" -o "$S/Contents/MacOS/TerminalWallLock"
xcrun swiftc -O -swift-version 5 -framework CoreGraphics "$SRC/Sources/LockApp/LockGate.swift" "$SRC/Sources/LockApp/Agent.swift" -o "$L/Contents/MacOS/lock-agent-bin"
xcrun swiftc -O -swift-version 5 "${core[@]}" "$SRC/Sources/ConfigCLI/main.swift" -o "$OUT/config-tool"
mkdir -p "$L/Contents/Resources"
cp "$SRC/Resources/TerminalWall.icns" "$L/Contents/Resources/"
cp "$SRC/Resources/Info.plist" "$S/Contents/Info.plist"
python3 - "$D" "$L" "$SRC/VERSION" <<'PY'
import plistlib,sys,pathlib
for path,identifier,name,exe in [(sys.argv[1],'com.local.terminalwall.v1.desktop','TerminalWall','TerminalWall'),(sys.argv[2],'com.local.terminalwall.v1.lock','TerminalWall Lock v1','lock-agent')]:
    p=pathlib.Path(path)/'Contents/Info.plist'
    p.write_bytes(plistlib.dumps(dict(CFBundleIdentifier=identifier,CFBundleName=name,CFBundleExecutable=exe,CFBundlePackageType='APPL',CFBundleVersion='106',CFBundleShortVersionString='1.0.0',TerminalWallVersion=pathlib.Path(sys.argv[3]).read_text().strip(),CFBundleIconFile='TerminalWall',LSUIElement=True,NSHighResolutionCapable=True,LSMinimumSystemVersion='14.0')))
PY
cat > "$L/Contents/MacOS/lock-agent" <<'SH'
#!/bin/bash
# LaunchServices/Login Items invokes this wrapper without command-line options.
set -eu
umask 077
ROOT="$HOME/Library/Application Support/TerminalWall/v1"
LOG="$ROOT/lock-app.log"
[[ -d "$ROOT" ]] || exit 1
if [[ -f "$LOG" && $(/usr/bin/stat -f %z "$LOG") -gt 1048576 ]]; then mv -f "$LOG" "$LOG.previous"; fi
exec "$(dirname "$0")/lock-agent-bin" --apply >> "$LOG" 2>&1
SH
chmod +x "$L/Contents/MacOS/lock-agent"
for bundle in "$D" "$L" "$S"; do /usr/bin/plutil -lint "$bundle/Contents/Info.plist"; done
# Sign executable helper, then outer bundles. Saver gets signed after binding the per-user bridge during install.
/usr/bin/codesign --force --sign - "$L/Contents/MacOS/lock-agent-bin"
for item in "$L" "$S" "$OUT/collector" "$OUT/config-tool"; do /usr/bin/codesign --force --sign - "$item"; /usr/bin/codesign --verify "$item"; done
R="$D/Contents/Resources/Runtime"; P="$D/Contents/Resources/Distribution"
mkdir -p "$R/btop-config/btop" "$P"
cp "$OUT/collector" "$OUT/config-tool" "$R/"
cp "$SRC/Resources/"{btop.conf,tmux.conf,watchdog.sh} "$R/"
cp "$SRC/Resources/btop.conf" "$R/btop-config/btop/btop.conf"
cp -R "$SRC/Config/presets" "$R/"
cp "$SRC/Config/default.json" "$R/default.json"
cp "$SRC/Resources/Quick Start.html" "$D/Contents/Resources/"
cp "$SRC/Resources/TerminalWall.icns" "$D/Contents/Resources/"
cp "$SRC/scripts/"{terminalwall,configure.py,runtime-config.py,services.sh,manage.command} "$R/"
cp "$SRC/VERSION" "$SRC/uninstall.sh" "$R/"
cp "$SRC/scripts/"{manage-installation.sh,restore-backup.sh} "$P/"
cp -R "$S" "$L" "$P/"
/usr/bin/codesign --force --sign - "$D"
/usr/bin/codesign --verify --deep --strict "$D"
rm -rf -- "$OUT/.swift-cache" "$OUT/.clang-cache"
printf 'Build complete: %s\n' "$OUT"
