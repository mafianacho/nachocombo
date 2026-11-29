#!/bin/bash
# Packages build/NachoCombo.app into dist/ as zip + dmg + SHA256SUMS.txt.
# Usage: VERSION=0.1.0 scripts/package.sh   (run scripts/build-app.sh first)
#
# The dmg opens as a drag-to-Applications window: NachoCombo.app on the left, an arrow in between, an Applications
# shortcut on the right. dmgbuild (pinned in scripts/dmg/requirements.txt, installed into build/dmg-venv on first use)
# writes the Finder window into .DS_Store itself, so no Finder or AppleScript is needed and it also works on a runner
# without a GUI session. The window layout is design/dmg/layout.json, the picture is design/dmg/background.png (+ @2x).
# Needs Python 3.10 or newer (PYTHON=/path/to/python3 to pick one; the macOS system python3 is only 3.9) and network access
# to PyPI the first time.
# Verify the result with scripts/verify-dmg.sh dist/NachoCombo-<version>-macos.dmg.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:?set VERSION, e.g. VERSION=0.1.0}"
APP="build/NachoCombo.app"
DMG="dist/NachoCombo-$VERSION-macos.dmg"
VOLNAME="Nacho Combo"
DMG_VENV="build/dmg-venv"
LAYOUT="design/dmg/layout.json"
BG_1X="design/dmg/background.png"
BG_2X="design/dmg/background@2x.png"
[ -d "$APP" ] || { echo "missing $APP; run scripts/build-app.sh first" >&2; exit 1; }

# --- dmgbuild in its own venv (pure-Python wheels pinned by version and sha256) ---
PYTHON="${PYTHON:-python3}"
command -v "$PYTHON" >/dev/null || { echo "$PYTHON not found; install Python 3.10+ or set PYTHON=/path/to/python3" >&2; exit 1; }
"$PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' || {
  echo "dmg packaging needs Python 3.10 or newer, but $PYTHON is $("$PYTHON" -V 2>&1); set PYTHON=/path/to/python3" >&2
  exit 1
}
STAMP="$(shasum -a 256 scripts/dmg/requirements.txt | cut -d' ' -f1)-$("$PYTHON" -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
if [ "$(cat "$DMG_VENV/.stamp" 2>/dev/null || true)" != "$STAMP" ]; then
  echo "== setting up $DMG_VENV"
  rm -rf "$DMG_VENV"
  "$PYTHON" -m venv "$DMG_VENV"
  "$DMG_VENV/bin/python" -m pip install --disable-pip-version-check --no-input --quiet \
    --require-hashes --only-binary=:all: --no-deps -r scripts/dmg/requirements.txt
  echo "$STAMP" > "$DMG_VENV/.stamp"
fi

# --- background: PNG 1x + @2x -> one multi-resolution TIFF (Retina shows the @2x picture) ---
"$PYTHON" -I scripts/dmg/check-background.py "$LAYOUT" "$BG_1X" "$BG_2X"
mkdir -p build/dmg
tiffutil -cathidpicheck "$BG_1X" "$BG_2X" -out build/dmg/background.tiff

rm -rf dist && mkdir dist
ditto -c -k --keepParent "$APP" "dist/NachoCombo-$VERSION-macos.zip"
"$DMG_VENV/bin/dmgbuild" -s scripts/dmg/settings.py \
  -D "app=$APP" -D "background=build/dmg/background.tiff" -D "layout=$LAYOUT" \
  "$VOLNAME" "$DMG"
(cd dist && shasum -a 256 "NachoCombo-$VERSION-macos.zip" "NachoCombo-$VERSION-macos.dmg" > SHA256SUMS.txt)
ls -l dist
cat dist/SHA256SUMS.txt
