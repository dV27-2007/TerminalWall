#!/bin/bash
# Runtime service lifecycle; sourced by CLI and tested with a mock launchctl.
labelpath(){ printf '%s/Library/LaunchAgents/%s.%s.plist' "$HOME" "$PREFIX" "$1"; }
service_pid(){ launchctl print "$DOMAIN/$PREFIX.$1" 2>/dev/null | awk '/^[[:space:]]*pid = [0-9]+/ {print $3; exit}' || true; }
wait_running(){
  local name=$1 previous=${2:-} i pid
  for ((i=0;i<60;i++)); do
    pid=$(service_pid "$name")
    if [[ -n "$pid" && "$pid" != "$previous" ]] && kill -0 "$pid" 2>/dev/null; then
      sleep 0.3
      [[ $(service_pid "$name") == "$pid" ]] && return 0
    fi
    sleep 0.2
  done
  echo "Service did not reach running state: $name (see $ROOT/$name.log)" >&2; return 1
}
stop_service(){
  local i
  launchctl bootout "$DOMAIN/$PREFIX.$1" 2>/dev/null || true
  for ((i=0;i<60;i++)); do
    if ! launchctl print "$DOMAIN/$PREFIX.$1" >/dev/null 2>&1; then return 0; fi
    sleep 0.2
  done
  echo "Cannot stop $1; service still loaded after timeout" >&2; return 1
}
start_service(){
  local p pid; p=$(labelpath "$1"); [[ -f "$p" ]] || return 1
  pid=$(service_pid "$1"); [[ -z "$pid" ]] || return 0
  if ! launchctl print "$DOMAIN/$PREFIX.$1" >/dev/null 2>&1; then launchctl bootstrap "$DOMAIN" "$p" || return 1; fi
  if [[ -z $(service_pid "$1") ]]; then launchctl kickstart "$DOMAIN/$PREFIX.$1" || return 1; fi
  wait_running "$1"
}
restart_service(){
  local previous; previous=$(service_pid "$1")
  if [[ -n "$previous" ]]; then
    if launchctl kickstart -k "$DOMAIN/$PREFIX.$1" && wait_running "$1" "$previous"; then return 0; fi
    echo "Retrying $1 with an orderly stop/start" >&2
  fi
  stop_service "$1" && start_service "$1"
}
