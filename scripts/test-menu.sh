#!/bin/bash
set -euo pipefail
[[ $# == 1 ]] || { echo 'Usage: bash scripts/test-menu.sh BUILD_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"; B=$1
TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX");trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export MACOSX_DEPLOYMENT_TARGET=14.0
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$TMP/swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$TMP/clang-cache}"
APP="$TMP/TerminalWall Test.app";ditto "$B/TerminalWall.app" "$APP"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.terminalwall.lifecycle-test' "$APP/Contents/Info.plist"
python3 - "$SRC/Sources/Desktop/main.swift" "$TMP/DesktopLibrary.swift" <<'PYCODE'
import sys,pathlib
s=pathlib.Path(sys.argv[1]).read_text();pathlib.Path(sys.argv[2]).write_text(s[:s.index('\numask(0o077)\nlet app=')])
PYCODE
C="$SRC/Sources/Common"
swiftc -swift-version 5 -framework AppKit -framework CoreGraphics "$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift" "$C/Shared.swift" "$C/WidgetView.swift" "$C/ClassicLockView.swift" "$C/Docker.swift" "$C/ProviderEngine.swift" "$SRC/Sources/Management/"*.swift "$TMP/DesktopLibrary.swift" "$SRC/Tests/MenuLifecycle.swift" -o "$APP/Contents/MacOS/TerminalWall"
codesign --force --sign - "$APP"
python3 - "$APP" "$TMP" <<'PY'
import os, pathlib, plistlib, subprocess, sys, time
app,root=map(pathlib.Path,sys.argv[1:])
runtime=root/'runtime'
assert plistlib.loads((app/'Contents/Info.plist').read_bytes())['LSUIElement'] is True
tool=app/'Contents/Resources/Runtime/config-tool'
subprocess.run([tool,'services',str(root),str(app),str(runtime),str(root)],check=True)
agents=list(root.glob('*.plist'))
assert len(agents)==2
desktop=plistlib.loads((root/'com.local.terminalwall.v1.desktop.plist').read_bytes())
assert desktop['ProgramArguments']==[str(app/'Contents/MacOS/TerminalWall'),'--background']
assert desktop['RunAtLoad'] and not desktop['KeepAlive']
result=subprocess.run([desktop['ProgramArguments'][0],'--background','--runtime',runtime],timeout=35,capture_output=True,text=True)
print(result.stdout);print(result.stderr)
assert result.returncode==0 and 'FAIL:' not in result.stderr and 'PASS:' in result.stdout
pid=int((runtime/'test-pid').read_text())
for _ in range(50):
    try: os.kill(pid,0)
    except ProcessLookupError:break
    time.sleep(.1)
else: raise AssertionError('Child collector still running after Quit')
print('PASS: agent metadata, background login arguments, no Lock trigger job, Quit and child process exit')
PY
