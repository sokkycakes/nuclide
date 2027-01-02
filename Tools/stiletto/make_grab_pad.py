#!/usr/bin/env python3
"""Pad pictures for the grab mini game from Xelu's Stadia_Dpad*.png.

usage: make_grab_pad.py <folder with the five pictures>
Writes into base/gfx/hud/grab: pad.png (nothing pressed) and one overlay per
arm holding only what the press lights up, white (own pick) and pink (the
opponent's). Stacked over pad.png they equal the design's "lighten" layers.
Needs Pillow.
"""
import os
import sys
from PIL import Image, ImageChops

PINK = (255, 120, 190)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../base/gfx/hud/grab")
load = lambda n: Image.open(os.path.join(sys.argv[1], "Stadia_Dpad%s.png" % n)).convert("RGBA")
base = load("")
base.save(os.path.join(OUT, "pad.png"))
for name in ("Up", "Right", "Down", "Left"):
    lit = ImageChops.lighter(base, load("_" + name)).convert("RGB")
    gain = ImageChops.subtract(lit, base.convert("RGB")).convert("L")
    keep = gain.point(lambda v: 255 if v > 2 else 0)
    for color, tint in (("white", None), ("pink", PINK)):
        pic = lit if tint is None else ImageChops.lighter(base.convert("RGB"), ImageChops.multiply(lit, Image.new("RGB", lit.size, tint)))
        pic = pic.copy()
        pic.putalpha(keep)
        pic.save(os.path.join(OUT, "%s_%s.png" % (color, name.lower())))
