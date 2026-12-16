#!/bin/bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"; TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX"); trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export MACOSX_DEPLOYMENT_TARGET=14.0
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$TMP/swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$TMP/clang-cache}"
C="$SRC/Sources/Common"
# Compile the actual product model and desktop types without starting the application run loop.
python3 - "$SRC/Sources/Desktop/main.swift" "$TMP/DesktopLibrary.swift" <<'PYCODE'
import sys,pathlib
s=pathlib.Path(sys.argv[1]).read_text();pathlib.Path(sys.argv[2]).write_text(s[:s.index('\numask(0o077)\nlet app=')])
PYCODE
swiftc -swift-version 5 -framework AppKit -framework CoreGraphics "$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift" "$C/Shared.swift" "$C/WidgetView.swift" "$C/ClassicLockView.swift" "$C/Docker.swift" "$C/ProviderEngine.swift" "$SRC/Sources/Management/"*.swift "$TMP/DesktopLibrary.swift" "$SRC/Tests/ManagementModelTests.swift" -o "$TMP/management-tests"
"$TMP/management-tests" --runtime "$TMP/runtime" "$SRC/Config/presets"
