#!/usr/bin/env python3
"""Checks that the committed background PNGs match design/dmg/layout.json (1x = window size, @2x = exactly twice).

usage: check-background.py <layout.json> <background.png> <background@2x.png>
Standard library only. Exits non-zero with a message when a file is missing, is not a PNG, or has the wrong size.
"""
import json
import struct
import sys


def png_size(path):
    with open(path, "rb") as fp:
        head = fp.read(24)
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        raise ValueError("%s is not a PNG" % path)
    return struct.unpack(">II", head[16:24])


def main(argv):
    if len(argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    layout_path, one_x, two_x = argv[1:]
    with open(layout_path, encoding="utf-8") as fp:
        win = json.load(fp)["window"]
    want = {one_x: (win["width"], win["height"]), two_x: (win["width"] * 2, win["height"] * 2)}
    bad = False
    for path, size in want.items():
        try:
            got = png_size(path)
        except (OSError, ValueError) as err:
            print("error: %s" % err, file=sys.stderr)
            bad = True
            continue
        if got != size:
            print("error: %s is %dx%d px, design/dmg/layout.json needs %dx%d" % ((path,) + got + size), file=sys.stderr)
            bad = True
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
