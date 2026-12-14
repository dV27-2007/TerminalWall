#!/bin/bash
# Explicit restoration of a private TerminalWall upgrade backup. Never starts the experimental helper.
set -euo pipefail
[[ $(uname -s) == Darwin && $(id -u) != 0 && $# == 1 ]] || { echo 'Usage: bash scripts/restore-backup.sh BACKUP_DIRECTORY'; exit 2; }
PARENT="$HOME/Library/Application Support/TerminalWall"; ROOT="$PARENT/v1"
BRIDGE="/Users/Shared/TerminalWall-v1-$(id -u)"; APP="$HOME/Applications/TerminalWall.app"
SAVER="$HOME/Library/Screen Savers/TerminalWall v1.saver"; PLISTS="$HOME/Library/LaunchAgents"; DOMAIN="gui/$(id -u)"
BACKUP=$1
[[ "$BACKUP" == "$PARENT"/backup-* && -d "$BACKUP/runtime" && ! -L "$BACKUP" && $(stat -f %u "$BACKUP") == $(id -u) ]] || { echo 'Not an owned TerminalWall runtime backup'; exit 1; }
for d in "$ROOT" "$BRIDGE"; do [[ -d "$d" && ! -L "$d" && $(stat -f %u "$d") == $(id -u) ]] || { echo 'Unsafe current runtime'; exit 1; }; done
[[ ! -e "$PARENT/.installation-lock" ]] || { echo 'An installation is active'; exit 1; }
# Validate every backup destination before stopping the working runtime.
for pair in "$APP|com.local.terminalwall.v1.desktop" "$SAVER|com.local.terminalwall.v1.saver"; do
 path=${pair%|*}; identifier=${pair##*|}
 if [[ -e "$path" ]]; then [[ ! -L "$path" && $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$path/Contents/Info.plist") == "$identifier" ]] || exit 1; fi
done
[[ -f "$BACKUP/bridge/config.json" ]] || { echo 'Backup has no configuration'; exit 1; }
GUARD="$PARENT/.installation-lock";mkdir "$GUARD";trap 'rmdir "$GUARD" 2>/dev/null || true' EXIT
if [[ -x "$ROOT/terminalwall" ]]; then "$ROOT/terminalwall" lock-stop; fi
for name in desktop collector; do
 launchctl bootout "$DOMAIN/com.local.terminalwall.v1.$name" 2>/dev/null || true
 for ((i=0;i<100;i++)); do if ! launchctl print "$DOMAIN/com.local.terminalwall.v1.$name" >/dev/null 2>&1; then break; fi; sleep .1; done
 ! launchctl print "$DOMAIN/com.local.terminalwall.v1.$name" >/dev/null 2>&1 || { echo "Cannot stop $name"; exit 1; }
done
TMP=$(mktemp -d "$PARENT/.restore.XXXXXX")
ditto "$BACKUP/runtime" "$TMP/runtime"
# Retain the displaced new runtime as another recovery artifact.
mv "$ROOT" "$TMP/displaced-runtime";mv "$TMP/runtime" "$ROOT"
for n in config.json applied.json previous-applied.json; do
 if [[ -f "$BACKUP/bridge/$n" ]]; then cp "$BACKUP/bridge/$n" "$BRIDGE/.restore-config";chmod 600 "$BRIDGE/.restore-config";mv -f "$BRIDGE/.restore-config" "$BRIDGE/$n";else rm -f "$BRIDGE/$n";fi
done
if [[ -d "$BACKUP/TerminalWall.app" ]]; then rm -rf -- "$APP";ditto "$BACKUP/TerminalWall.app" "$APP";elif [[ -d "$APP" ]];then rm -rf -- "$APP";fi
if [[ -d "$BACKUP/saver" ]]; then rm -rf -- "$SAVER";ditto "$BACKUP/saver" "$SAVER";fi
for name in desktop collector;do
 label="com.local.terminalwall.v1.$name";rm -f "$PLISTS/$label.plist"
 if [[ -f "$BACKUP/plists/$label.plist" ]];then cp "$BACKUP/plists/$label.plist" "$PLISTS/";launchctl enable "$DOMAIN/$label";launchctl bootstrap "$DOMAIN" "$PLISTS/$label.plist";fi
done
echo "Restored backup. Displaced runtime retained at $TMP/displaced-runtime. Experimental Lock helper remains stopped."
