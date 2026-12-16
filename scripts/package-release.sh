#!/bin/bash
# Prepare local ad hoc signed, unnotarized distribution assets; never publishes or installs.
set -euo pipefail
[[ $(uname -s) == Darwin && $# == 2 ]] || { echo 'Usage: bash scripts/package-release.sh BUILD_DIRECTORY OUTPUT_DIRECTORY'; exit 2; }
SRC="$(cd "$(dirname "$0")/.." && pwd)"; BUILD=$1; OUT=$2; VERSION=$(cat "$SRC/VERSION"); ARCH=$(uname -m)
[[ $ARCH != arm64 ]] || ARCH=arm64
mkdir -p "$OUT";OUT="$(cd "$OUT" && pwd)"
APP="$BUILD/TerminalWall.app";[[ -d "$APP" ]] || { echo 'Missing app'; exit 1; }
codesign --verify --deep --strict "$APP"
TMP=$(mktemp -d);trap 'rm -rf "$TMP"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
BASE="TerminalWall-$VERSION-macOS-$ARCH"
ditto --norsrc --noextattr -c -k --keepParent "$APP" "$OUT/$BASE.zip"
mkdir "$TMP/verify";ditto -x -k "$OUT/$BASE.zip" "$TMP/verify";codesign --verify --deep --strict "$TMP/verify/TerminalWall.app"
# Whitelist source files; never include generated outputs, a Git history, backups or local runtime data.
python3 - "$SRC" "$OUT/TerminalWall-$VERSION-source.zip" <<'PYCODE'
import pathlib,sys,zipfile
src=pathlib.Path(sys.argv[1]);roots=['.github','Sources','Resources','Config','Examples','Tests','scripts','docs'];top=['.gitignore','README.md','LICENSE','CHANGELOG.md','CONTRIBUTING.md','SECURITY.md','THIRD-PARTY-NOTICES.md','VERSION','install.sh','upgrade.sh','uninstall.sh','Manage TerminalWall.command']
files=[src/n for n in top if (src/n).is_file()]
for root in roots:
 files.extend(f for f in (src/root).rglob('*') if f.is_file() and f.relative_to(src).as_posix() != 'docs/media/desktop-screen.png' and not f.is_symlink() and not any(x in f.parts for x in ['__pycache__','.DS_Store','.git']) and f.suffix not in ['.pyc','.log','.ansi','.pid','.sock'])
with zipfile.ZipFile(sys.argv[2],'w',zipfile.ZIP_DEFLATED) as z:
 for f in sorted(set(files)):z.write(f,'TerminalWall/'+str(f.relative_to(src)))
PYCODE
mkdir "$TMP/dmg";ditto --norsrc --noextattr "$APP" "$TMP/dmg/TerminalWall.app"
cat > "$TMP/dmg/Read Me First.txt" <<TEXT
TerminalWall $VERSION

1. Open TerminalWall.app.
2. Choose General > Install / Upgrade. The app installs under your user account and preserves existing settings.
3. Choose Presets from the terminal icon in the menu bar. Closing the editor keeps the desktop running.

This build is ad hoc signed, not Developer ID signed or Apple notarized.
Verify the ZIP/DMG checksum before opening it. Consult Apple's app-specific Privacy & Security controls only if you trust the source. Never disable Gatekeeper, SIP or authentication globally.

The native Screen Saver and optional undocumented Lock activation are separate. Experimental activation remains disabled by default. No animation is visible while a display is physically asleep.

An existing working installation is upgraded only when you choose to install this build. See README and docs/INSTALLATION.md in the source archive.
TEXT
hdiutil create -quiet -volname "TerminalWall $VERSION" -srcfolder "$TMP/dmg" -fs HFS+ -format UDZO "$OUT/$BASE.dmg"
hdiutil verify "$OUT/$BASE.dmg"
(
 cd "$OUT"
 shasum -a 256 "$BASE.zip" "$BASE.dmg" "TerminalWall-$VERSION-source.zip" > SHA256SUMS.txt
 shasum -a 256 -c SHA256SUMS.txt
)
printf 'Local release assets prepared: %s\n' "$OUT"
