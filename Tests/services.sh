#!/bin/bash
# Portable stateful mock of launchctl; no real services or processes are touched.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"; TMP=$(mktemp -d "${TW_RUN:-${TMPDIR:-/tmp}}/tw-test-XXXXXXXX"); trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
export HOME="$TMP"; ROOT="$TMP/runtime"; DOMAIN=gui/501; PREFIX=test.tw
mkdir -p "$ROOT" "$HOME/Library/LaunchAgents"; touch "$HOME/Library/LaunchAgents/$PREFIX.desktop.plist"
printf running > "$TMP/state"; printf 100 > "$TMP/pid"; printf 0 > "$TMP/delay"; printf normal > "$TMP/mode"
launchctl(){
  local op=$1 state; state=$(cat "$TMP/state"); shift
  printf '%s %s\n' "$op" "$*" >> "$TMP/calls"
  case "$op" in
    print)
      case "$state" in
        running) printf 'state = running\n    pid = %s\n' "$(cat "$TMP/pid")" ;;
        stopping) local n; n=$(cat "$TMP/delay"); if ((n>0)); then printf '%s' "$((n-1))" > "$TMP/delay"; printf 'state = stopping\n'; else printf absent > "$TMP/state"; return 1; fi ;;
        loaded) printf 'state = waiting\n' ;;
        *) return 1;;
      esac ;;
    kickstart)
      if [[ ${1:-} == -k && $(cat "$TMP/mode") == failkick ]]; then return 1; fi
      printf running > "$TMP/state"; printf 101 > "$TMP/pid" ;;
    bootout) printf stopping > "$TMP/state"; printf 3 > "$TMP/delay" ;;
    bootstrap) printf running > "$TMP/state"; printf 102 > "$TMP/pid" ;;
    *) return 1;;
  esac
}
# Don't send signals to real processes or delay unit tests.
kill(){ [[ "$1" == -0 && "$2" =~ ^[0-9]+$ ]]; }
sleep(){ :; }
source "$SRC/scripts/services.sh"
restart_service desktop
[[ $(service_pid desktop) == 101 ]]; ! grep -q '^bootout ' "$TMP/calls"
: > "$TMP/calls"; printf failkick > "$TMP/mode"
restart_service desktop
[[ $(service_pid desktop) == 102 ]]; grep -q '^bootout ' "$TMP/calls"; grep -q '^bootstrap ' "$TMP/calls"
stop_service desktop; [[ $(cat "$TMP/state") == absent ]]
start_service desktop; [[ $(service_pid desktop) == 102 ]]
# Starting an already running service must be idempotent.
: > "$TMP/calls"; start_service desktop; ! grep -Eq '^kickstart |^bootstrap ' "$TMP/calls"
printf 'PASS: service restart, delayed unload, fallback, idempotent start (mock launchctl)\n'
