#!/bin/bash
# Reversible v1 upgrade; preserves configuration and the existing optional Lock app.
set -euo pipefail
[[ $# == 0 ]] || { echo 'Usage: bash upgrade.sh'; exit 2; }
SRC="$(cd "$(dirname "$0")" && pwd)"
[[ -d "$HOME/Library/Application Support/TerminalWall/v1" ]] || { echo 'Use install.sh for a fresh install'; exit 1; }
exec bash "$SRC/install.sh"
