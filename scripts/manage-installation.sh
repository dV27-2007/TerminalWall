#!/bin/bash
# No compiler, source checkout, private trigger, sudo, or network required.
set -euo pipefail
[[ $(uname -s) == Darwin && $(id -u) != 0 ]] || { echo 'Run on macOS without sudo'; exit 1; }
umask 077
PARENT="$HOME/Library/Application Support/TerminalWall"; ROOT="$PARENT/v1"
BRIDGE="/Users/Shared/TerminalWall-v1-$(id -u)"; SAVER="$HOME/Library/Screen Savers/TerminalWall v1.saver"
DOMAIN="gui/$(id -u)"; PREFIX=com.local.terminalwall.v1
APPS="$HOME/Applications"; APP="$APPS/TerminalWall.app"; PLISTS="$HOME/Library/LaunchAgents"
owned_directory(){ [[ ! -L "$1" && -d "$1" && $(stat -f %u "$1") == $(id -u) ]]; }
safe_bundle(){ [[ ! -L "$1" && $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist" 2>/dev/null) == "$2" ]]; }
service_stop(){
  local name=$1 i
  launchctl bootout "$DOMAIN/$PREFIX.$name" 2>/dev/null || true
  for ((i=0;i<50;i++)); do if ! launchctl print "$DOMAIN/$PREFIX.$name" >/dev/null 2>&1; then return 0; fi; sleep .1; done
  echo "Cannot unload $name" >&2; return 1
}
service_start(){
  local name=$1 i
  launchctl enable "$DOMAIN/$PREFIX.$name"
  launchctl bootstrap "$DOMAIN" "$PLISTS/$PREFIX.$name.plist"
  for ((i=0;i<50;i++)); do if launchctl print "$DOMAIN/$PREFIX.$name" 2>/dev/null | grep -q 'state = running'; then return 0; fi; sleep .1; done
  echo "Cannot start $name" >&2; return 1
}
case "${1:-}" in
  install)
    [[ $# == 2 || ( $# == 3 && ( $3 == --with-lock || $3 == --reopen ) ) ]] || exit 2
    SOURCE=$2; R="$SOURCE/Contents/Resources/Runtime"; D="$SOURCE/Contents/Resources/Distribution"
    TW_RELEASE_VERSION=$(cat "$R/VERSION")
    [[ "$TW_RELEASE_VERSION" =~ ^[0-9][0-9A-Za-z.+-]*$ && ${#TW_RELEASE_VERSION} -le 48 ]] || { echo 'Invalid release version'; exit 1; }
    safe_bundle "$SOURCE" com.local.terminalwall.v1.desktop || { echo 'Unexpected source app'; exit 1; }
    codesign --verify --deep --strict "$SOURCE"
    [[ -x "$R/config-tool" && -x "$R/collector" ]] || { echo 'Incomplete app'; exit 1; }
    for d in "$ROOT" "$BRIDGE"; do if [[ -e "$d" || -L "$d" ]]; then owned_directory "$d" || { echo "Unsafe destination: $d"; exit 1; }; fi; done
    if [[ -e "$APP" || -L "$APP" ]]; then safe_bundle "$APP" com.local.terminalwall.v1.desktop || { echo 'Destination is not TerminalWall'; exit 1; }; fi
    if [[ -e "$SAVER" || -L "$SAVER" ]]; then safe_bundle "$SAVER" com.local.terminalwall.v1.saver || { echo 'Saver destination is not TerminalWall'; exit 1; }; fi
    [[ ! -f "$ROOT/.apply-lock" && ! -d "$ROOT/.apply-lock" ]] || { echo 'An apply operation is active'; exit 1; }
    mkdir -p "$PARENT" "$APPS" "$PLISTS" "$HOME/Library/Screen Savers"
    GUARD="$PARENT/.installation-lock"; mkdir "$GUARD" 2>/dev/null || { echo 'Another installation is running'; exit 1; }
    TMP=$(mktemp -d); BACKUP=$(mktemp -d "$PARENT/backup-$TW_RELEASE_VERSION.XXXXXX")
    changed=false; committed=false; existed_root=false; existed_bridge=false; existed_app=false; existed_saver=false
    [[ ! -d "$ROOT" ]] || existed_root=true; [[ ! -d "$BRIDGE" ]] || existed_bridge=true
    [[ ! -d "$APP" ]] || existed_app=true; [[ ! -d "$SAVER" ]] || existed_saver=true
    # launchctl enable is required for bootstrap. Restore any prior opt-out
    # after starting the current session, including rollback after a failed update.
    disabled=()
    if $existed_root; then
      ditto "$ROOT" "$BACKUP/runtime"
      for n in desktop collector; do
        if launchctl print-disabled "$DOMAIN" 2>/dev/null | grep -F "\"$PREFIX.$n\"" | grep -Eq '=>[[:space:]]*(disabled|true)'; then disabled+=("$n"); fi
      done
    fi
    if $existed_bridge; then mkdir "$BACKUP/bridge"; for n in config.json applied.json previous-applied.json; do if [[ -f "$BRIDGE/$n" && ! -L "$BRIDGE/$n" ]]; then cp "$BRIDGE/$n" "$BACKUP/bridge/$n"; fi; done; fi
    if $existed_app; then ditto "$APP" "$BACKUP/TerminalWall.app"; fi
    if $existed_saver; then ditto "$SAVER" "$BACKUP/saver"; fi
    mkdir "$BACKUP/plists"
    for n in desktop collector; do if [[ -f "$PLISTS/$PREFIX.$n.plist" ]]; then cp "$PLISTS/$PREFIX.$n.plist" "$BACKUP/plists/"; fi; done
    restore(){
      service_stop desktop || true; service_stop collector || true
      rm -rf -- "$ROOT" "$APP" "$SAVER"
      if $existed_root; then ditto "$BACKUP/runtime" "$ROOT"; fi
      if $existed_app; then ditto "$BACKUP/TerminalWall.app" "$APP"; fi
      if $existed_saver; then ditto "$BACKUP/saver" "$SAVER"; fi
      if $existed_bridge; then
        for n in config.json applied.json previous-applied.json; do rm -f "$BRIDGE/$n"; if [[ -f "$BACKUP/bridge/$n" ]]; then cp "$BACKUP/bridge/$n" "$BRIDGE/$n"; fi; done
      else rm -rf -- "$BRIDGE"; fi
      for n in desktop collector; do rm -f "$PLISTS/$PREFIX.$n.plist"; if [[ -f "$BACKUP/plists/$PREFIX.$n.plist" ]]; then cp "$BACKUP/plists/$PREFIX.$n.plist" "$PLISTS/"; service_start "$n" || true; fi; done
    }
    cleanup(){
      local rc=$?; trap - EXIT
      if $changed && ! $committed; then set +e; restore; echo "Upgrade failed; restored owned components from $BACKUP" >&2; fi
      if $changed; then
        for n in "${disabled[@]:-}"; do
          if [[ -n "$n" ]]; then launchctl disable "$DOMAIN/$PREFIX.$n" || { echo "Check Launch at Login for $n" >&2; rc=1; }; fi
        done
      fi
      rm -rf -- "$TMP" "$GUARD"; exit "$rc"
    }
    trap cleanup EXIT
    ditto "$SOURCE" "$TMP/TerminalWall.app"
    ditto "$D/TerminalWall v1.saver" "$TMP/saver"
    printf '%s\n' "$BRIDGE" > "$TMP/saver/Contents/Resources/bridge-path.txt"
    codesign --force --sign - "$TMP/saver"; codesign --verify --strict "$TMP/saver"
    if [[ -f "$BRIDGE/applied.json" ]]; then "$R/config-tool" validate "$BRIDGE/applied.json"; fi
    if $existed_bridge; then "$R/config-tool" validate "$BRIDGE/config.json"; else "$R/config-tool" validate "$R/default.json"; fi
    "$R/config-tool" services "$ROOT" "$APP" "$BRIDGE" "$TMP"
    # Preflight complete. Only TerminalWall-owned runtime components are now changed.
    changed=true
    service_stop desktop; service_stop collector
    if [[ -x "$ROOT/terminalwall" ]]; then "$ROOT/terminalwall" lock-stop; fi
    # Running copies keep their old executable vnode until quit. LaunchAgent copies were stopped above.
    mkdir -p "$ROOT" "$BRIDGE"; chmod 700 "$ROOT" "$BRIDGE"
    rm -rf -- "$APP"; ditto "$TMP/TerminalWall.app" "$APP"
    for item in collector config-tool terminalwall configure.py runtime-config.py services.sh manage.command VERSION uninstall.sh btop.conf tmux.conf watchdog.sh; do if [[ "$item" == btop.conf && -f "$ROOT/$item" ]]; then continue; fi; cp "$R/$item" "$ROOT/$item"; done
    [[ ! -L "$ROOT/presets" ]] || { echo 'Unexpected presets link'; exit 1; }
    ditto "$R/presets" "$ROOT/presets"
    cp "$ROOT/manage.command" "$ROOT/Manage TerminalWall.command"
    if [[ -d "$ROOT/TerminalWall.app" && ! -L "$ROOT/TerminalWall.app" ]]; then safe_bundle "$ROOT/TerminalWall.app" com.local.terminalwall.v1.desktop || exit 1; rm -rf -- "$ROOT/TerminalWall.app"; fi
    ln -sfn "$APP" "$ROOT/TerminalWall.app"
    if ! $existed_bridge; then cp "$R/default.json" "$BRIDGE/config.json"; fi
    if [[ ! -e "$ROOT/config.json" ]]; then ln -s "$BRIDGE/config.json" "$ROOT/config.json"; fi
    # A saved draft may intentionally differ from the live configuration.
    if [[ ! -f "$BRIDGE/applied.json" ]]; then "$ROOT/config-tool" apply "$BRIDGE"; fi
    cp "$BRIDGE/applied.json" "$ROOT/last-applied.json"
    mkdir -p "$ROOT/btop-config/btop"; cp "$R/btop-config/btop/btop.conf" "$ROOT/btop-config/btop/btop.conf"
    rm -rf -- "$SAVER"; ditto "$TMP/saver" "$SAVER"
    # The tested optional LaunchServices Lock app is preserved on upgrades. Installation never starts it.
    if [[ ${3:-} == --with-lock && ! -e "$ROOT/TerminalWall Lock v1.app" ]]; then ditto "$D/TerminalWall Lock v1.app" "$ROOT/TerminalWall Lock v1.app"; touch "$ROOT/lock-enabled"; fi
    for n in collector desktop; do cp "$TMP/$PREFIX.$n.plist" "$PLISTS/"; service_start "$n"; done
    committed=true
    echo "Installed TerminalWall $TW_RELEASE_VERSION. Backup: $BACKUP"
    echo 'Select TerminalWall v1 in macOS Screen Saver settings. Experimental Lock activation remains stopped.'
    if [[ ${3:-} == --reopen ]]; then /usr/bin/open "$APP"; fi
    ;;
  install-lock-helper)
    [[ $# == 2 ]] || exit 2
    SOURCE=$2; HELPER="$SOURCE/Contents/Resources/Distribution/TerminalWall Lock v1.app"
    owned_directory "$ROOT" || { echo 'Install the runtime first'; exit 1; }
    safe_bundle "$HELPER" com.local.terminalwall.v1.lock || { echo 'Unexpected helper bundle'; exit 1; }
    codesign --verify --deep --strict "$HELPER"
    if [[ -e "$ROOT/TerminalWall Lock v1.app" || -L "$ROOT/TerminalWall Lock v1.app" ]]; then
      safe_bundle "$ROOT/TerminalWall Lock v1.app" com.local.terminalwall.v1.lock || exit 1
      echo 'Existing helper preserved. No activation or Login Item changes.'
    else
      ditto "$HELPER" "$ROOT/TerminalWall Lock v1.app"
      echo 'Optional helper installed. It remains stopped and is not a Login Item.'
    fi
    touch "$ROOT/lock-enabled"
    ;;
  login-on)
    [[ -x "$ROOT/terminalwall" ]] || { echo 'Install the runtime first'; exit 1; }
    for n in desktop collector; do launchctl enable "$DOMAIN/$PREFIX.$n"; if ! launchctl print "$DOMAIN/$PREFIX.$n" >/dev/null 2>&1; then service_start "$n"; fi; done
    echo 'Launch at login enabled.'
    ;;
  login-off)
    for n in desktop collector; do launchctl disable "$DOMAIN/$PREFIX.$n"; done
    echo 'Launch at login disabled. Current wallpaper remains running.'
    ;;
  uninstall)
    [[ -x "$ROOT/terminalwall" ]] || { echo 'No installed runtime'; exit 1; }
    "$ROOT/terminalwall" lock-stop
    for n in desktop collector; do service_stop "$n"; launchctl disable "$DOMAIN/$PREFIX.$n"; rm -f "$PLISTS/$PREFIX.$n.plist"; done
    if [[ -e "$SAVER" ]]; then safe_bundle "$SAVER" com.local.terminalwall.v1.saver || exit 1; rm -rf -- "$SAVER"; fi
    if [[ -e "$APP" ]]; then safe_bundle "$APP" com.local.terminalwall.v1.desktop || exit 1; rm -rf -- "$APP"; fi
    # Keep user configuration, presets, btop preferences, logs and backups. Remove only known product files.
    for item in collector config-tool terminalwall configure.py runtime-config.py services.sh manage.command 'Manage TerminalWall.command' VERSION uninstall.sh tmux.conf watchdog.sh; do rm -f "$ROOT/$item"; done
    if [[ -L "$ROOT/TerminalWall.app" ]]; then rm -f "$ROOT/TerminalWall.app"; fi
    echo 'TerminalWall runtime uninstalled. User settings and upgrade backups retained. Remove the optional Lock app Login Item in System Settings.' 
    ;;
  *) echo 'Usage: manage-installation.sh install APP [--with-lock|--reopen] | install-lock-helper APP | login-on | login-off | uninstall'; exit 2;;
esac
