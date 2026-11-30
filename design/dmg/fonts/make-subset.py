#!/usr/bin/env python3
"""Cuts the few Hangul glyphs of the dmg background out of Noto Sans CJK KR Bold (SIL OFL 1.1).

Why: Resources/Fonts has no Hangul, and the Korean line of the dmg background must look the same on any render machine.
The subset is renamed "Nacho DMG KR" (OFL: a modified version must not keep the original name) and its licence notice
is in NotoSansCJK-OFL.txt next to it.

usage: python3 design/dmg/fonts/make-subset.py <NotoSansCJK-Bold.ttc> [text]
needs fonttools (dev time only; `pip install fonttools`). Run it again whenever the Korean line in background.html changes.
"""
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTCollection, TTFont

DEFAULT_TEXT = "Applications 폴더로 끌어다 놓으세요"
FAMILY = "Nacho DMG KR"
out = pathlib.Path(__file__).with_name("NachoDmgKR-Bold-subset.otf")

src = pathlib.Path(sys.argv[1])
text = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_TEXT
face = None
for f in TTCollection(src).fonts:
    if f["name"].getDebugName(1) == "Noto Sans CJK KR":
        face = f
        break
if face is None:
    sys.exit("no 'Noto Sans CJK KR' face in " + str(src))

opts = subset.Options()
opts.layout_features = ["kern"]
opts.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
opts.notdef_outline = True
opts.hinting = False
sub = subset.Subsetter(opts)
sub.populate(text=text)
sub.subset(face)

names = face["name"]
for rec in list(names.names):
    if rec.nameID in (1, 16):
        rec.string = FAMILY
    elif rec.nameID == 4:
        rec.string = FAMILY + " Bold"
    elif rec.nameID == 6:
        rec.string = FAMILY.replace(" ", "") + "-Bold"
    elif rec.nameID == 3:
        rec.string = FAMILY.replace(" ", "") + "-Bold-subset"
face.save(out)
print(out, out.stat().st_size, "bytes")
