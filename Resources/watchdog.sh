#!/bin/sh
# Run btop in foreground so its input/output remain a real terminal. Monitor a lease in a side process.
lease=$1; config=$2; shift 2
export XDG_CONFIG_HOME="$config" LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
parent=$$
(
  while kill -0 "$parent" 2>/dev/null; do
    sleep 5
    modified=$(/usr/bin/stat -f %m "$lease" 2>/dev/null) || modified=0
    now=$(/bin/date +%s)
    if [ $((now-modified)) -gt 20 ]; then kill -TERM "$parent" 2>/dev/null; exit; fi
  done
) &
# exec preserves the PID watched above; no external state survives btop exit.
exec "$@"
