#!/usr/bin/env python3
"""Prepares fonts for the relief letters. Needs fonttools, brotli and skia-pathops.

Distance fields break where outlines overlap, so these get merged. Some fonts also
lose their digits, which then come from a clearer font. The Open Font License asks
for a new name after a change. Usage: tools/make_title_fonts.py <source> <target> <name> [nodigits]
"""
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.removeOverlaps import removeOverlaps

source, target, name = sys.argv[1:4]
font = TTFont(source)
if "nodigits" in sys.argv:
    options = subset.Options(layout_features=["*"], name_IDs=["*"], notdef_outline=True)
    job = subset.Subsetter(options)
    job.populate(unicodes=[c for c in font.getBestCmap() if not 0x30 <= c <= 0x39])
    job.subset(font)
removeOverlaps(font)
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 6, 16):
        record.string = name.replace(" ", "") if record.nameID == 6 else name
font.flavor = "woff2"
font.save(target)
