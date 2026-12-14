#!/bin/bash
set -euo pipefail
[[ $# == 0 ]] || { echo 'Usage: bash uninstall.sh (settings retained; inspect remaining files before manual deletion)'; exit 2; }
APP="$HOME/Applications/TerminalWall.app"
[[ -f "$APP/Contents/Resources/Distribution/manage-installation.sh" ]] || { echo 'Installed runtime manager not found. Restore its backup before using the matching older uninstaller.'; exit 1; }
echo 'Select an Apple Screen Saver and remove TerminalWall Lock v1 from Login Items first.'
read -r -p 'Type YES when completed: ' answer
[[ $answer == YES ]] || exit 2
exec bash "$APP/Contents/Resources/Distribution/manage-installation.sh" uninstall
