#!/bin/bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"; TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX"); trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$TMP/swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$TMP/clang-cache}"
C="$SRC/Sources/Common"; APP="$TMP/Lifecycle.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Lifecycle</string><key>CFBundleIdentifier</key><string>com.terminalwall.lifecycle-tests</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
mkdir -m 700 "$TMP/runtime"
printf '%s\n' "$TMP/runtime" > "$APP/Contents/Resources/bridge-path.txt"
swiftc -swift-version 5 -framework AppKit -framework ScreenSaver "$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift" "$C/Shared.swift" "$C/WidgetView.swift" "$C/ClassicLockView.swift" "$SRC/Sources/ScreenSaver/Saver.swift" "$SRC/Tests/SaverLifecycle.swift" -o "$APP/Contents/MacOS/Lifecycle"
"$APP/Contents/MacOS/Lifecycle" "$TMP/runtime" "$SRC/Config/presets/nord-workspace.json"
