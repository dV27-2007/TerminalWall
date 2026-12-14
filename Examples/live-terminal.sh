#!/bin/sh
# A minimal non-interactive terminal dashboard. Stop through TerminalWall.
trap 'exit 0' TERM INT HUP
while :; do
  printf '\033[2J\033[H\033[1;32mLOCAL SYSTEM\033[0m\n\n'
  /bin/date
  printf '\n'
  /usr/bin/uptime
  printf '\n'
  /bin/df -h /
  sleep 2
done
