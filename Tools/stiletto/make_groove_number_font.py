#!/usr/bin/env python3
"""HUD's Helvetica Neue 97 Black Condensed Oblique with the slant baked in.

The HUD font keeps upright outlines and slants them with its CFF FontMatrix,
which drawstring (stb_truetype) ignores. Needs fonttools.
Writes base/fonts/GrooveNumber.otf (digits: Doom number) and
base/fonts/GrooveText.otf (all glyphs: Groove Action callouts).
"""
import os
from fontTools import subset
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "base")


def bake(text, out):
    font = TTFont(os.path.join(ROOT, "data/web/hud/assets/fonts/HelveticaNeue97BlackCondensedOblique.otf"))
    sub = subset.Subsetter(subset.Options(layout_features=[], hinting=False, desubroutinize=True))
    if text:
        sub.populate(text=text)
    else:
        sub.populate(unicodes=font.getBestCmap().keys())
    sub.subset(font)

    top = font["CFF "].cff[0]
    xx, _, slant, _, _, _ = top.FontMatrix
    glyphs = font.getGlyphSet()
    baked = {}
    for name in font.getGlyphOrder():
        pen = T2CharStringPen(glyphs[name].width, glyphs)
        glyphs[name].draw(TransformPen(pen, (1, 0, slant / xx, 1, 0, 0)))
        old = top.CharStrings[name]
        baked[name] = pen.getCharString(old.private, old.globalSubrs)
    for name, glyph in baked.items():
        top.CharStrings[name] = glyph
    top.FontMatrix = [0.001, 0, 0, 0.001, 0, 0]
    font.save(os.path.join(ROOT, "fonts", out))


bake("0123456789", "GrooveNumber.otf")
bake(None, "GrooveText.otf")
