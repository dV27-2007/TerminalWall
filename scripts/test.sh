#!/bin/bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"; TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX"); trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export SWIFT_MODULECACHE_PATH="${SWIFT_MODULECACHE_PATH:-$TMP/swift-cache}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$TMP/clang-cache}"
C="$SRC/Sources/Common"
core=("$C/ANSI.swift" "$C/Settings.swift" "$C/Widgets.swift" "$C/Runtime.swift" "$C/CommandRunner.swift")
swiftc -swift-version 5 "${core[@]}" "$SRC/Sources/LockApp/LockGate.swift" "$SRC/Tests/main.swift" -o "$TMP/test"; "$TMP/test"
swiftc -swift-version 5 "${core[@]}" "$SRC/Sources/ConfigCLI/main.swift" -o "$TMP/config-tool"
"$TMP/config-tool" validate "$SRC/Config/default.json"
for f in "$SRC/Config/presets/"*.json "$SRC/Examples/presets/"*.json; do "$TMP/config-tool" validate "$f"; done
cp -R "$SRC/Config/presets" "$TMP/"; cp "$SRC/Config/default.json" "$TMP/config.json"; cp "$SRC/Resources/btop.conf" "$TMP/"
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" set desktop.width 0.42
cp "$TMP/config.json" "$TMP/expected.json"
if python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" set desktop.width 9; then echo 'Invalid update accepted'; exit 1; fi
cmp "$TMP/config.json" "$TMP/expected.json"
if python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" set desktop.unknown true; then echo 'Unknown key accepted'; exit 1; fi
cmp "$TMP/config.json" "$TMP/expected.json"
printf 'cancel\n' | python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" configure >/dev/null
cmp "$TMP/config.json" "$TMP/expected.json"
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" preset privacy
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" set terminal.refreshSeconds 2
python3 "$SRC/scripts/runtime-config.py" "$TMP" "$TMP/config.json"
grep -qx 'update_ms = 2000' "$TMP/btop-runtime.conf"
cmp "$TMP/btop-runtime.conf" "$TMP/btop-config/btop/btop.conf"
python3 - "$TMP/config.json" <<'PY'
import json,sys
c=json.load(open(sys.argv[1])); assert not c['lock']['showBtop'] and not c['lock']['showDocker']; assert c['docker']['hideContainerNames']
PY
# Source/panel operations are atomic and default-deny custom lock output.
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" source command /usr/bin/top -o cpu
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" panel command /bin/df -h
python3 - "$TMP/config.json" <<'PY'
import json,sys
c=json.load(open(sys.argv[1])); assert c['terminal']['provider']=='command' and c['terminal']['arguments']==['-o','cpu']; assert c['desktop']['panelProvider']=='command' and c['desktop']['panelArguments']==['-h']; assert not c['lock']['allowCustomTerminal']
PY
cp "$TMP/config.json" "$TMP/expected.json"
if python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" source command top; then echo 'Relative source accepted'; exit 1; fi
cmp "$TMP/config.json" "$TMP/expected.json"
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" preset blank
python3 - "$TMP/config.json" <<'PY'
import json,sys
c=json.load(open(sys.argv[1])); assert not c['desktop']['showBtop'] and not c['desktop']['showDocker'] and not c['lock']['showBtop'] and not c['lock']['showDocker']
for key in ['provider','executable','arguments','label']: c['terminal'].pop(key)
for key in ['panelProvider','panelExecutable','panelArguments','panelTitle']: c['desktop'].pop(key)
c['lock'].pop('allowCustomTerminal'); c['theme']['background']='#123456';json.dump(c,open(sys.argv[1],'w'))
PY
"$TMP/config-tool" validate "$TMP/config.json"
python3 "$SRC/scripts/configure.py" "$TMP" "$TMP/config.json" migrate "$SRC/Config/default.json"
python3 - "$TMP/config.json" <<'PY'
import json,sys
c=json.load(open(sys.argv[1])); assert c['terminal']['provider']=='btop' and c['desktop']['panelProvider']=='docker' and c['theme']['background']=='#123456' and not c['desktop']['showBtop']
PY
bash "$SRC/Tests/services.sh"
python3 "$SRC/Tests/installation.py"
bash "$SRC/scripts/test-saver.sh"
bash "$SRC/scripts/test-management.sh"
for f in "$SRC/"*.sh "$SRC/scripts/"*.sh "$SRC/scripts/terminalwall" "$SRC/Resources/watchdog.sh"; do bash -n "$f"; done
find "$SRC/Sources" -name '*.swift' -print0 | while IFS= read -r -d '' f; do swiftc -frontend -parse "$f"; done
printf 'PASS: all presets, atomic rejected edits, runtime config, shell and Swift syntax\n'
