"""Draws two signs into the icon fonts that they were made without: layers and swap_horiz.

python Tools/draw-signs.py

Tools/make-media.py cuts the fonts out of Google's Material Symbols, and that file is not kept here. Both names are
in its list, so the next run with it puts Google's own drawings in place of these. Until then they are drawn here:
lines of 2 dp with round ends in a box of 24, as all others at this weight (iconography.md).
"""
import math
import re
from pathlib import Path

from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
# From MaterialSymbolsRounded.codepoints.
CODES = {"layers": 0xE53B, "swap_horiz": 0xE8D4}
EM, BOX, HALF = 960, 24, 1.0

# In dp from the top left corner, as Material's own drawings are written down.
UPPER = [(12, 3.6), (19.6, 9.4), (12, 15.2), (4.4, 9.4)]
LOWER = [(4.4, 14.4), (12, 20.2), (19.6, 14.4)]
SIGNS = {
    "layers": ([UPPER + UPPER[:1], LOWER], [UPPER]),
    "swap_horiz": ([[(20, 8), (10.5, 8)], [(16.6, 4.6), (20, 8), (16.6, 11.4)], [(4, 16), (13.5, 16)], [(7.4, 12.6), (4, 16), (7.4, 19.4)]], []),
}


def area(points):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))


def contour(pen, points):
    """All contours turn the same way, so where they overlap the sign stays filled."""
    points = [(round(x * EM / BOX), round((BOX - y) * EM / BOX)) for x, y in points]
    if area(points) > 0:
        points.reverse()
    pen.moveTo(points[0])
    for point in points[1:]:
        pen.lineTo(point)
    pen.closePath()


def stroke(pen, a, b):
    turn, steps = math.atan2(b[1] - a[1], b[0] - a[0]), 12
    ends = []
    for (x, y), start in ((b, turn - math.pi / 2), (a, turn + math.pi / 2)):
        ends += [(x + HALF * math.cos(start + math.pi * i / steps), y + HALF * math.sin(start + math.pi * i / steps)) for i in range(steps + 1)]
    contour(pen, ends)


def draw(font, filled):
    for name, code in CODES.items():
        lines, areas = SIGNS[name]
        pen = TTGlyphPen(None)
        for line in lines:
            for a, b in zip(line, line[1:]):
                stroke(pen, a, b)
        for points in areas if filled else ():
            contour(pen, points)
        glyph = pen.glyph()
        glyph_name = f"uni{code:04X}"
        if glyph_name not in font.getGlyphOrder():
            font.setGlyphOrder(font.getGlyphOrder() + [glyph_name])
        font["glyf"][glyph_name] = glyph
        glyph.recalcBounds(font["glyf"])
        # The width of a sign as in make-media.py.
        font["hmtx"][glyph_name] = (EM * 9 // 10, glyph.xMin)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[code] = glyph_name


def main():
    for name, filled in (("Outlined", False), ("Filled", True)):
        path = ROOT / "Media" / "Fonts" / f"Icons-{name}.ttf"
        font = TTFont(path)
        draw(font, filled)
        font.save(path)
    data = ROOT / "Theme" / "IconData.lua"
    text = data.read_bytes().decode("utf-8")
    head, body, tail = re.match(r"(.*?T\.IconData = \{\r?\n)(.*?)(\}.*)", text, re.S).groups()
    end = "\r\n" if "\r\n" in text else "\n"
    lines = {line.split(" =")[0].strip(): line for line in body.splitlines()}
    for name, code in CODES.items():
        lines[name] = "\t%s = \"%s\"," % (name, "".join(f"\\{byte}" for byte in chr(code).encode("utf-8")))
    data.write_bytes((head + "".join(lines[name] + end for name in sorted(lines)) + tail).encode("utf-8"))


if __name__ == "__main__":
    main()
