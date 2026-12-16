#!/bin/bash
set -euo pipefail
[[ $# == 2 ]] || { echo 'Usage: bash scripts/capture-media.sh BUILD_DIRECTORY OUTPUT_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"; B=$1; OUT=$2
TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX");trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export MACOSX_DEPLOYMENT_TARGET=14.0
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$TMP/swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$TMP/clang-cache}"
APP="$TMP/TerminalWall Media.app";ditto "$B/TerminalWall.app" "$APP"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.terminalwall.release-media' "$APP/Contents/Info.plist"
python3 - "$SRC/Sources/Desktop/main.swift" "$TMP/DesktopLibrary.swift" <<'PYCODE'
import sys,pathlib
s=pathlib.Path(sys.argv[1]).read_text();pathlib.Path(sys.argv[2]).write_text(s[:s.index('\numask(0o077)\nlet app=')])
PYCODE
C="$SRC/Sources/Common"
swiftc -swift-version 5 -framework AppKit -framework CoreGraphics -framework ImageIO -framework ScreenCaptureKit "$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift" "$C/Shared.swift" "$C/WidgetView.swift" "$C/ClassicLockView.swift" "$C/Docker.swift" "$C/ProviderEngine.swift" "$SRC/Sources/Management/"*.swift "$TMP/DesktopLibrary.swift" "$SRC/scripts/ReleaseMedia.swift" -o "$APP/Contents/MacOS/TerminalWall"
codesign --force --sign - "$APP"
"$APP/Contents/MacOS/TerminalWall" --runtime "$TMP/runtime" --output "$OUT"
if [[ "${TW_EDITOR_MEDIA:-}" == 1 ]];then
    for f in classic-editor add-widget custom-command;do [[ -s "$OUT/$f.png" ]] || exit 1;done
    exit 0
fi
[[ -s "$OUT/menu-bar.png" ]] || { echo "Status menu was not captured" >&2; exit 1; }
