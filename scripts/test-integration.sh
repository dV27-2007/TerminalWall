#!/bin/bash
# Requires optional btop/tmux and a graphical macOS login session; uses only disposable runtimes.
set -euo pipefail
trap 'exit 130' INT
trap 'exit 143' TERM HUP
[[ $# == 1 ]] || { echo 'Usage: bash scripts/test-integration.sh BUILD_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"
python3 "$SRC/scripts/test-guard.py" run 110 collector python3 "$SRC/Tests/collector-integration.py" "$1"
python3 "$SRC/scripts/test-guard.py" run 100 menu bash "$SRC/scripts/test-menu.sh" "$1"
python3 "$SRC/scripts/test-guard.py" run 150 presets python3 "$SRC/Tests/preset-integration.py" "$1"
