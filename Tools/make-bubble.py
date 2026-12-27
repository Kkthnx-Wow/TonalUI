"""Draws the game's speech bubble in our look: python Tools/make-bubble.py [RRGGBB]

In dungeons and raids no addon may touch the bubbles (Chat/Bubbles.lua), so there the pictures of the game
have to change instead. Writes both to Extras/Interface/Tooltips. A player copies the folder Interface into
_forever_, which already has one, and restarts the game. The color is fixed: a picture cannot follow the class color.

The places are those of interface/tooltips/chatbubble and chatbubblevertical in the game's list of atlases,
the tail begins where the game's own does.
"""
import math
import struct
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Extras" / "Interface" / "Tooltips"
# night of the palette, without a hue. The bubble lies INSET inside its frame, as the game's does.
COLOR, INSET, RADIUS = "1E2021", 5, 16
CELL, WHOLE = 32, 96
# The shadow: how far down it falls, how dark it is at the edge. It ends within INSET.
FALL, DARK = 1, 0.35
FINE = 8


def outside(x, y):
    """How far a point lies outside the bubble, in pixels. Negative inside."""
    half = WHOLE / 2 - INSET - RADIUS
    dx, dy = max(abs(x - WHOLE / 2) - half, 0), max(abs(y - WHOLE / 2) - half, 0)
    return math.hypot(dx, dy) - RADIUS


def in_tail(x, y):
    """A triangle with a round tip. Its sides lean all the way, as the game does not say how much the bubble covers."""
    top, tip, half, round_ = 5, 21, 12, 2
    middle = CELL
    if y < top:
        return False
    slope = half / (tip - top)
    # The circle that touches both sides from within.
    lean = math.hypot(1, slope)
    center = tip - round_ * lean / slope
    touch = center + round_ * slope / lean
    if y <= touch:
        return abs(x - middle) <= (tip - y) * slope
    return math.hypot(x - middle, y - center) <= round_


def share(test, x, y):
    steps = [(i + 0.5) / FINE for i in range(FINE)]
    return sum(test(x + a, y + b) for a in steps for b in steps) / FINE ** 2


def pixel(color, body, shadow):
    alpha = body + shadow * (1 - body)
    # Clear pixels keep the color, or a dark rim shows when the game smooths them.
    mixed = tuple(round(c * body / alpha) if alpha else c for c in color)
    return mixed + (round(alpha * 255),)


def whole(color):
    image = Image.new("RGBA", (WHOLE + 2, WHOLE + 2))
    for y in range(-1, WHOLE + 1):
        for x in range(-1, WHOLE + 1):
            body = share(lambda a, b: outside(a, b) <= 0, x, y)
            off = max(outside(x + 0.5, y + 0.5 - FALL), 0)
            shadow = DARK * max(0, 1 - off / (INSET - FALL)) ** 2
            image.putpixel((x + 1, y + 1), pixel(color, body, shadow))
    return image


def save(image, path):
    """BLP2 with 256 colors and 8 bits of alpha, without smaller copies."""
    size, pixels = image.width * image.height, list(image.get_flattened_data())
    colors = sorted({p[:3] for p in pixels})
    if len(colors) > 256:
        raise SystemExit("too many colors")
    place = {c: i for i, c in enumerate(colors)}
    palette = b"".join(bytes((b, g, r, 255)) for r, g, b in colors).ljust(1024, b"\0")
    head = b"BLP2" + struct.pack("<I4B2I", 1, 1, 8, 8, 0, *image.size)
    head += struct.pack("<16I", 148 + 1024, *[0] * 15) + struct.pack("<16I", 2 * size, *[0] * 15)
    path.write_bytes(head + palette + bytes(place[p[:3]] for p in pixels) + bytes(p[3] for p in pixels))
    print(path, image.size, len(colors), "colors")


def main(color):
    color = tuple(bytes.fromhex(color))
    clear = color + (0,)
    bubble = whole(color)
    sheet = Image.new("RGBA", (128, 256), clear)

    def cut(column, row, left, top):
        # With one pixel around it, for the smoothing.
        x, y = column * CELL, row * CELL
        sheet.paste(bubble.crop((x, y, x + CELL + 2, y + CELL + 2)), (left - 1, top - 1))

    cut(1, 1, 67, 69)
    cut(0, 2, 1, 135)
    cut(2, 2, 1, 169)
    cut(0, 0, 1, 203)
    cut(2, 0, 35, 135)
    # The edges repeat, so one line of the middle fills them.
    middle = 1 + WHOLE // 2
    for row, top in ((2, 1), (0, 35)):
        line = bubble.crop((middle, row * CELL, middle + 1, row * CELL + CELL + 2))
        sheet.paste(line.resize((128, CELL + 2)), (0, top - 1))
    for y in range(64):
        for x in range(64):
            body = share(in_tail, x, y)
            sheet.putpixel((1 + x, 69 + y), pixel(color, body, 0))

    sides = Image.new("RGBA", (128, 32), clear)
    for column, left in ((0, 1), (2, 35)):
        line = bubble.crop((column * CELL, middle, column * CELL + CELL + 2, middle + 1))
        sides.paste(line.resize((CELL + 2, 32)), (left - 1, 0))

    OUT.mkdir(parents=True, exist_ok=True)
    save(sheet, OUT / "ChatBubble.blp")
    save(sides, OUT / "ChatBubbleVertical.blp")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else COLOR)
