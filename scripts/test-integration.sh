#!/bin/bash
# Requires optional btop/tmux and a graphical macOS login session; uses only disposable runtimes.
set -euo pipefail
[[ $# == 1 ]] || { echo 'Usage: bash scripts/test-integration.sh BUILD_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"
python3 "$SRC/Tests/collector-integration.py" "$1"
