#!/bin/bash
# Checks a dmg made by scripts/package.sh: image integrity, volume name, the drag-to-Applications contents and the Finder
# window files. Mounts it read-only under a temporary folder and always detaches again. Exits non-zero on the first
# problem. Used by hand, by CI and by QA.
# Usage: scripts/verify-dmg.sh dist/NachoCombo-<version>-macos.dmg
set -uo pipefail
DMG="${1:?usage: scripts/verify-dmg.sh <dmg>}"
[ -f "$DMG" ] || { echo "FAIL: $DMG not found" >&2; exit 1; }
EXPECT_VOLNAME="Nacho Combo"

MNT="$(mktemp -d "${TMPDIR:-/tmp}/verify-dmg.XXXXXX")"
ATTACHED=0
cleanup() {
  if [ "$ATTACHED" = 1 ]; then
    hdiutil detach "$MNT" -quiet >/dev/null 2>&1 || hdiutil detach "$MNT" -force -quiet >/dev/null 2>&1 || true
  fi
  rmdir "$MNT" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok:   $*"; }

hdiutil verify "$DMG" >/dev/null || fail "hdiutil verify failed for $DMG"
pass "hdiutil verify"

FORMAT="$(hdiutil imageinfo "$DMG" -format 2>/dev/null)" || fail "hdiutil imageinfo failed"
[ "$FORMAT" = "UDZO" ] || fail "image format is '$FORMAT', expected UDZO"
pass "format UDZO"

hdiutil attach "$DMG" -readonly -nobrowse -noautoopen -mountpoint "$MNT" >/dev/null || fail "hdiutil attach failed"
ATTACHED=1

VOLNAME="$(diskutil info -plist "$MNT" 2>/dev/null | plutil -extract VolumeName raw -o - - 2>/dev/null)" || VOLNAME=""
[ "$VOLNAME" = "$EXPECT_VOLNAME" ] || fail "volume name is '$VOLNAME', expected '$EXPECT_VOLNAME'"
pass "volume name '$VOLNAME'"

[ -L "$MNT/Applications" ] || fail "Applications is not a symbolic link"
TARGET="$(readlink "$MNT/Applications")"
[ "$TARGET" = "/Applications" ] || fail "Applications points to '$TARGET', expected /Applications"
pass "Applications -> /Applications"

[ -d "$MNT/NachoCombo.app" ] || fail "NachoCombo.app is missing"
[ -f "$MNT/NachoCombo.app/Contents/Info.plist" ] || fail "NachoCombo.app has no Contents/Info.plist"
pass "NachoCombo.app present"
if [ -d "$MNT/NachoCombo.app/Contents/_CodeSignature" ]; then
  codesign --verify --deep --strict "$MNT/NachoCombo.app" 2>&1 || fail "code signature of NachoCombo.app inside the dmg is broken"
  pass "code signature intact inside the dmg"
fi

# dmgbuild keeps the picture as a hidden .background.<ext>; a .background/ folder (create-dmg style) is accepted as well.
BG=""
for f in "$MNT"/.background.* "$MNT"/.background/*; do
  case "$f" in *.png|*.tif|*.tiff|*.jpg|*.jpeg) [ -f "$f" ] && BG="$f" && break ;; esac
done
[ -n "$BG" ] || fail "no hidden background image (.background.* or .background/*) on the volume"
[ -s "$BG" ] || fail "background image $BG is empty"
pass "background image ${BG#"$MNT"/}"

[ -s "$MNT/.DS_Store" ] || fail ".DS_Store is missing or empty (no window layout)"
pass ".DS_Store present"

echo "verify-dmg: all checks passed for $DMG"
