"""Draws the warrior, hunter and priest pictures for make-classes.py: python Tools/draw-classes.py <folder>

Flat, two-tone shapes in the style of the other class pictures, with the outlines of the game's
own class icons: a curved sword with a crescent guard, a recurve bow, a holy mace. Each part is
built along an axis and then turned, drawn four times larger and shrunk, so edges stay smooth.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE, SS = 1024, 4


class Canvas:
    def __init__(self, angle, center, scale=1.0):
        self.image = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)
        self.cos, self.sin = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        self.center, self.scale = center, scale

    def at(self, x, y):
        # Local x runs along the item, y across it; the whole item is turned by the angle.
        rx = x * self.cos - y * self.sin
        ry = x * self.sin + y * self.cos
        return ((self.center[0] + rx * self.scale) * SS, (self.center[1] + ry * self.scale) * SS)

    def poly(self, points, color):
        self.draw.polygon([self.at(x, y) for x, y in points], fill=color)

    def disc(self, x, y, r, color):
        cx, cy = self.at(x, y)
        r = r * self.scale * SS
        self.draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)

    def line(self, points, width, color):
        self.draw.line([self.at(x, y) for x, y in points], fill=color, width=round(width * self.scale * SS), joint="curve")

    def save(self, path):
        image = self.image.resize((SIZE, SIZE), Image.LANCZOS)
        left, top, right, bottom = image.getchannel("A").getbbox()
        if min(left, top, SIZE - right, SIZE - bottom) < 16:
            raise SystemExit(f"{path.name} runs off the picture: make its scale smaller")
        image.save(path)


def bezier(p0, p1, p2, p3, steps=48):
    out = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def band(line, width):
    """Both sides of a line of points, `width(i, n)` thick: returns left, middle and right."""
    left, right = [], []
    n = len(line)
    for i, (x, y) in enumerate(line):
        ax, ay = line[max(i - 1, 0)]
        bx, by = line[min(i + 1, n - 1)]
        dx, dy = bx - ax, by - ay
        length = math.hypot(dx, dy) or 1
        nx, ny = -dy / length, dx / length
        w = width(i, n) / 2
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    return left, line, right


def two_tone(canvas, line, width, light, dark):
    left, middle, right = band(line, width)
    canvas.poly(left + middle[::-1], light)
    canvas.poly(middle + right[::-1], dark)


# Colors of the other pictures in the set.
STEEL, STEEL_DARK = (214, 216, 222), (160, 164, 172)
GOLD, GOLD_DARK = (245, 180, 45), (200, 134, 42)
RUBY, RUBY_LIGHT = (221, 7, 36), (244, 56, 36)
LEATHER, LEATHER_DARK = (110, 60, 34), (78, 42, 24)
TEAL, TEAL_DARK = (2, 114, 120), (1, 80, 86)
WOOD, WOOD_DARK = (128, 54, 28), (98, 41, 23)
AMBER, AMBER_DARK = (224, 132, 46), (168, 86, 28)
CREAM, CREAM_DARK = (239, 230, 214), (205, 194, 176)
SILVER, SILVER_DARK, IRON = (224, 221, 221), (176, 174, 182), (100, 102, 112)
STONE, STONE_LIGHT = (40, 176, 190), (120, 226, 232)


def warrior(path):
    # The game's warrior: a broad blade rising to the upper right, a thin crescent guard, a short grip.
    c = Canvas(-45, (420, 600), 0.56)
    line = [(x, -110 * ((x - 60) / 1000) ** 2) for x in range(60, 1061, 16)]
    def width(i, n):
        t = i / (n - 1)
        return 260 - 50 * t if t < 0.84 else (260 - 50 * 0.84) * (1 - t) / 0.16
    two_tone(c, line, width, STEEL, STEEL_DARK)
    # The crescent: thin, its horns reaching forward along the blade.
    outer = bezier((230, -330), (90, -200), (90, 200), (230, 330))
    inner = bezier((250, 290), (150, 170), (150, -170), (250, -290))
    c.poly(outer + inner, GOLD)
    c.poly([p for p in outer if p[1] >= 0] + [p for p in inner if p[1] >= 0], GOLD_DARK)
    c.disc(110, 0, 62, GOLD_DARK)
    c.disc(110, 0, 44, RUBY)
    c.disc(98, -12, 18, RUBY_LIGHT)
    # A short leather grip with one gold ring and a small pommel.
    c.poly([(-190, -58), (60, -58), (60, 0), (-190, 0)], LEATHER)
    c.poly([(-190, 0), (60, 0), (60, 58), (-190, 58)], LEATHER_DARK)
    c.poly([(-90, -66), (-50, -66), (-50, 0), (-90, 0)], GOLD)
    c.poly([(-90, 0), (-50, 0), (-50, 66), (-90, 66)], GOLD_DARK)
    c.disc(-230, 0, 66, GOLD_DARK)
    c.poly([(-296, 0), (-282, -42), (-250, -64), (-210, -64), (-178, -42), (-164, 0)], GOLD)
    c.save(path)


def hunter(path):
    # The game's hunter, close up: the grip low on the left, one thick limb arching over to the
    # right, its tip curling down, and the string running from the tip down past the grip.
    c = Canvas(0, (0, 0))
    line = (bezier((170, 940), (220, 680), (300, 400), (450, 230))
            + bezier((450, 230), (600, 70), (790, 90), (840, 250))[1:]
            + bezier((840, 250), (870, 350), (830, 430), (770, 420))[1:])
    n = len(line)
    def width(i, count):
        t = i / (count - 1)
        return 200 - 120 * t
    two_tone(c, line, width, AMBER, AMBER_DARK)
    c.line([line[-1], (380, 960)], 18, CREAM)
    # A teal cap on the tip.
    two_tone(c, line[-8:], lambda i, k: 96, TEAL, TEAL_DARK)
    # The wrapped grip with teal bands.
    two_tone(c, line[:20], lambda i, k: 206, CREAM, CREAM_DARK)
    for at in (0, 18):
        two_tone(c, line[at:at + 4], lambda i, k: 216, TEAL, TEAL_DARK)
    c.save(path)


def priest(path):
    # The game's priest: a large square mace head with stones set in a silver lattice and flared
    # arms, on a short handle to the lower left.
    c = Canvas(-45, (440, 584), 0.62)
    c.poly([(-300, -58), (260, -58), (260, 0), (-300, 0)], WOOD)
    c.poly([(-300, 0), (260, 0), (260, 58), (-300, 58)], WOOD_DARK)
    for x in (-180, 180):
        c.poly([(x - 26, -68), (x + 26, -68), (x + 26, 0), (x - 26, 0)], SILVER)
        c.poly([(x - 26, 0), (x + 26, 0), (x + 26, 68), (x - 26, 68)], SILVER_DARK)
    c.poly([(-400, 0), (-320, -78), (-270, 0)], SILVER)
    c.poly([(-400, 0), (-270, 0), (-320, 78)], SILVER_DARK)
    hx = 560
    def p(angle, u, v):
        a = math.radians(angle)
        return (hx + u * math.cos(a) - v * math.sin(a), u * math.sin(a) + v * math.cos(a))
    # Flared arms on all four sides.
    for angle in (0, 90, 180, 270):
        c.poly([p(angle, 150, -150), p(angle, 300, -200), p(angle, 360, 0), p(angle, 300, 200), p(angle, 150, 150)], IRON)
        c.poly([p(angle, 160, -126), p(angle, 286, -168), p(angle, 334, 0), p(angle, 160, 0)], SILVER)
        c.poly([p(angle, 160, 0), p(angle, 334, 0), p(angle, 286, 168), p(angle, 160, 126)], SILVER_DARK)
    # The square block with a lattice of four stones.
    c.poly([(hx - 230, -230), (hx + 230, -230), (hx + 230, 230), (hx - 230, 230)], IRON)
    c.poly([(hx - 206, -206), (hx + 206, -206), (hx - 206, 206)], SILVER)
    c.poly([(hx + 206, -206), (hx + 206, 206), (hx - 206, 206)], SILVER_DARK)
    for gx in (-1, 1):
        for gy in (-1, 1):
            x0, y0 = hx + gx * 100, gy * 100
            c.poly([(x0 - 72, y0 - 72), (x0 + 72, y0 - 72), (x0 + 72, y0 + 72), (x0 - 72, y0 + 72)], STONE)
            c.poly([(x0 - 72, y0 - 72), (x0 + 72, y0 - 72), (x0 - 72, y0 + 72)], STONE_LIGHT)
    c.save(path)


def main(folder):
    folder.mkdir(parents=True, exist_ok=True)
    warrior(folder / "ClassIcon_Warrior.png")
    hunter(folder / "ClassIcon_Hunter.png")
    priest(folder / "ClassIcon_Priest.png")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(Path(sys.argv[1]))
