#!/usr/bin/env python3
"""Prepares the font for the relief letters. Needs fonttools, brotli and skia-pathops.

Distance fields break where outlines overlap, so these get merged.
The Open Font License asks for a new name after a change. Usage: tools/make_title_font.py <source> <target> <name>
"""
import sys

from fontTools.ttLib import TTFont
from fontTools.ttLib.removeOverlaps import removeOverlaps

source, target, name = sys.argv[1:4]
font = TTFont(source)
removeOverlaps(font)
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 6, 16):
        record.string = name.replace(" ", "") if record.nameID == 6 else name
font.flavor = "woff2"
font.save(target)
