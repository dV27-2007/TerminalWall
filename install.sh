#!/bin/bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
[[ $# == 0 || ( $# == 1 && $1 == --with-lock ) ]] || { echo 'Usage: bash install.sh [--with-lock]'; exit 2; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
bash "$SRC/scripts/test.sh"
bash "$SRC/scripts/build.sh" "$TMP/build"
bash "$SRC/scripts/manage-installation.sh" install "$TMP/build/TerminalWall.app" "$@"
