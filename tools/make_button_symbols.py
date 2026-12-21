"""Draws assets/ui/ButtonSymbols.ttf: the PlayStation button shapes, for use inside ordinary text.

The game's lettering has no such characters. Run with: python3 tools/make_button_symbols.py
Needs fontTools.
"""

import math
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

UPM, ASCENT, DESCENT = 2048, 1972, -588  # as Metamorphous, so lines keep their height
MIDDLE, HALF, STROKE, ADVANCE = 780, 900, 235, 2050
CX = ADVANCE / 2


def polygon(pen, points):
    pen.moveTo(points[0])
    for point in points[1:]:
        pen.lineTo(point)
    pen.closePath()


def ring(pen, radius, clockwise):
    steps = 16
    turn = -1 if clockwise else 1
    at = lambda i, r: (CX + r * math.cos(turn * i * math.pi / steps), MIDDLE + r * math.sin(turn * i * math.pi / steps))
    pen.moveTo(at(0, radius))
    for i in range(0, 2 * steps, 2):
        pen.qCurveTo(at(i + 1, radius / math.cos(math.pi / steps)), at(i + 2, radius))
    pen.closePath()


def regular(radius, corners, start, clockwise):
    turn = -1 if clockwise else 1
    angles = [start + turn * i * 2 * math.pi / corners for i in range(corners)]
    return [(CX + radius * math.cos(a), MIDDLE + radius * math.sin(a)) for a in angles]


def cross(pen):
    arm, half = HALF * 0.92, STROKE / 2 / math.sqrt(2)
    outline = [(0, 2 * half), (arm - half, arm + half), (arm + half, arm - half), (2 * half, 0)]
    points = []
    for _ in range(4):
        points += [(CX + x, MIDDLE + y) for x, y in outline[:-1]]
        outline = [(y, -x) for x, y in outline]
    polygon(pen, points)


def circle(pen):
    ring(pen, HALF, True)
    ring(pen, HALF - STROKE, False)


def square(pen):
    size = HALF * 0.9 * math.sqrt(2)
    polygon(pen, regular(size, 4, math.pi / 4, True))
    polygon(pen, regular(size - STROKE * math.sqrt(2), 4, math.pi / 4, False))


def triangle(pen):
    size, drop = HALF * 1.17, HALF * 0.22
    for radius, clockwise in ((size, True), (size - 2 * STROKE, False)):
        polygon(pen, [(x, y - drop) for x, y in regular(radius, 3, math.pi / 2, clockwise)])


SHAPES = {"cross": (0x2715, cross), "circle": (0x25CB, circle), "square": (0x25A1, square), "triangle": (0x25B3, triangle)}

glyphs = {".notdef": TTGlyphPen(None).glyph()}
for name, (_, draw) in SHAPES.items():
    pen = TTGlyphPen(None)
    draw(pen)
    glyphs[name] = pen.glyph()

font = FontBuilder(UPM, isTTF=True)
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap({code: name for name, (code, _) in SHAPES.items()})
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({name: (ADVANCE, getattr(glyph, "xMin", 0)) for name, glyph in glyphs.items()})
font.setupHorizontalHeader(ascent=ASCENT, descent=DESCENT)
font.setupNameTable({"familyName": "Button Symbols", "styleName": "Regular"})
font.setupOS2(sTypoAscender=ASCENT, sTypoDescender=DESCENT, usWinAscent=ASCENT, usWinDescent=-DESCENT)
font.setupPost()
font.save(Path(__file__).parent.parent / "assets/ui/ButtonSymbols.ttf")
