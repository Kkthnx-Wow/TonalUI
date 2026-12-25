"""Draws the pointer of the controller: Media/Shapes/Pointer-Whole-*.tga.

python Tools/make-pointer.py

A white chevron that points right, with a nearly black edge around it. It takes the place of the game's
picture in the game's own texture, and a color from the theme tints the white and leaves the edge dark.
All numbers are in the units of the game's own picture (gamepad-largecursor, 42 wide and 70 high),
which ours covers exactly. Measured in GamepadMenus.BLP on 2026-12-24: what can be seen of it
reaches from 10 to 33 across and from 10 to 63 down, and its tip lies at 33, 36.5.

Also Flyout-*.tga, the arrow on a button that opens a wheel. The game draws it 18 wide and 7 high
(Blizzard_Flyout/Flyout.xml) and turns it, so its dark edge is part of the picture: a color
from the theme tints the white and leaves the black.

Also Dot-*.tga, the sign for a new item: 8 wide with a dark edge of 1, in one picture because the game fades
and hides it as one.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

SHAPES = Path(__file__).resolve().parent.parent / "Media" / "Shapes"
WIDE, HIGH = 42, 70
LEFT, RIGHT, TOP, BOTTOM, TIP = 10, 33, 10, 63, 36.5
# UNCONFIRMED, both judged by the pictures: how wide the line is, and how far the edge stands out.
LINE, EDGE = 7, 1.5
# Heights of the files. The game makes no smaller copies of a picture, so there is one for every range of sizes.
SIZES = (64, 128, 256)
OVERSAMPLE = 48
# The triangle of Material's arrow_drop_up, 10 wide and 5 high, with an edge of 1 as dark as that of the buttons.
ARROW_WIDE, ARROW_HIGH, ARROW_EDGE, ARROW_ALPHA = 18, 7, 1, 0.6
ARROW_SIZES = (32, 64, 128)
DOT, DOT_EDGE = 8, 1
DOT_SIZES = (16, 32)
# How light the edge is before it is tinted: tone 12, as the role "night".
DARK = 31


def chevron(line, reach):
    big = Image.new("L", (WIDE * OVERSAMPLE, HIGH * OVERSAMPLE), 0)
    draw = ImageDraw.Draw(big)
    half = line / 2
    points = [(LEFT + half, TOP + half), (RIGHT - half, TIP), (LEFT + half, BOTTOM - half)]
    points = [(x * OVERSAMPLE, y * OVERSAMPLE) for x, y in points]
    draw.line(points, fill=255, width=round((line + 2 * reach) * OVERSAMPLE))
    # Round ends and a round tip.
    around = (half + reach) * OVERSAMPLE
    for x, y in points:
        draw.ellipse((x - around, y - around, x + around, y + around), fill=255)
    return big


def triangle(reach):
    big = Image.new("L", (ARROW_WIDE * OVERSAMPLE, ARROW_HIGH * OVERSAMPLE), 0)
    draw = ImageDraw.Draw(big)
    middle, top = ARROW_WIDE / 2, ARROW_EDGE
    points = [(middle, top), (middle + 5, top + 5), (middle - 5, top + 5)]
    points = [(x * OVERSAMPLE, y * OVERSAMPLE) for x, y in points]
    draw.polygon(points, fill=255)
    if reach:
        around = reach * OVERSAMPLE
        draw.line(points + points[:2], fill=255, width=round(2 * around))
        for x, y in points:
            draw.ellipse((x - around, y - around, x + around, y + around), fill=255)
    return big


def arrows():
    white, around = triangle(0), triangle(ARROW_EDGE)
    for size in ARROW_SIZES:
        # Half as high as wide, for the same reason as below.
        inner = white.resize((size, size // 2), Image.BOX)
        outer = around.resize((size, size // 2), Image.BOX).point(lambda value: round(value * ARROW_ALPHA))
        alpha = ImageChops.lighter(inner, outer)
        # The light part of what can be seen, so that no dark line lies between the two.
        light = Image.new("L", inner.size)
        light.putdata([round(255 * a / b) if b else 0 for a, b in zip(inner.getdata(), alpha.getdata())])
        Image.merge("RGBA", (light, light, light, alpha)).save(SHAPES / f"Flyout-{size}.tga", format="TGA", compression=None)


def dots():
    wide = DOT + 2 * DOT_EDGE
    for size in DOT_SIZES:
        inner, alpha = (Image.new("L", (size * OVERSAMPLE, size * OVERSAMPLE), 0) for _ in range(2))
        near = DOT_EDGE / wide * size * OVERSAMPLE
        end = size * OVERSAMPLE - 1
        ImageDraw.Draw(alpha).ellipse((0, 0, end, end), fill=255)
        ImageDraw.Draw(inner).ellipse((near, near, end - near, end - near), fill=255)
        inner, alpha = (big.resize((size, size), Image.BOX) for big in (inner, alpha))
        light = Image.new("L", inner.size)
        light.putdata([round(DARK + (255 - DARK) * a / b) if b else DARK for a, b in zip(inner.getdata(), alpha.getdata())])
        Image.merge("RGBA", (light, light, light, alpha)).save(SHAPES / f"Dot-{size}.tga", format="TGA", compression=None)


def main():
    arrows()
    dots()
    line, around = chevron(LINE, 0), chevron(LINE, EDGE)
    for size in SIZES:
        # Half as wide as high, because files have to be a power of two. The game stretches it back.
        inner, alpha = (big.resize((size // 2, size), Image.BOX) for big in (line, around))
        light = Image.new("L", inner.size)
        light.putdata([round(DARK + (255 - DARK) * a / b) if b else DARK for a, b in zip(inner.getdata(), alpha.getdata())])
        Image.merge("RGBA", (light, light, light, alpha)).save(SHAPES / f"Pointer-Whole-{size}.tga", format="TGA", compression=None)


if __name__ == "__main__":
    main()
