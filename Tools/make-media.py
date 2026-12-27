"""Makes the fonts and shapes in Media, and Theme/IconData.lua.

python Tools/make-media.py <folder with the source fonts>

Sources, both from Google's GitHub:
  Roboto-VF.ttf                  google/fonts, ofl/roboto
  MaterialSymbolsRounded-VF.ttf  google/material-design-icons, variablefont
  MaterialSymbolsRounded.codepoints, OFL.txt, Apache-icons.txt  (same places)
"""
import shutil
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
FONTS, SHAPES, LICENSES = (ROOT / "Media" / name for name in ("Fonts", "Shapes", "Licenses"))

ICONS = """account_circle chevron_left checkroom monitoring pets handshake logout power_settings_new code add apps map toolbar arrow_back arrow_downward arrow_drop_down arrow_forward arrow_upward assignment auto_stories back_hand backpack bedtime cardiology chat check
chevron_right close collections_bookmark content_copy crown dark_mode delete diamond do_not_disturb_on edit extension flag grid_view group groups handyman help
history_edu home hourglass_top info keyboard keyboard_arrow_down keyboard_arrow_up light_mode location_on location_searching lock mail menu menu_book more_vert music_note
notifications open_with paid palette person refresh remove search sentiment_dissatisfied sentiment_neutral sentiment_satisfied settings shield shopping_cart skull sort zoom_in zoom_out undo redo restart_alt star
swords tune volume_up wifi
layers swap_horiz sports_esports change_history circle square my_location beenhere location_off push_pin keep_off archive unarchive restore_from_trash delete_forever""".split()

# Radii in pixels. A file is exactly two corners wide, because the game shrinks the corners of one that is larger
# than the place it is drawn in. Files have to be a power of two. Anything between uses the next larger one, scaled down.
RADII = [4, 8, 16, 32, 64]
RING_WIDTHS = [1, 2, 3, 4, 6]
# More lines for Media.NearRing alone. Among the others they would change every ring that Media.Ring picks.
NEAR_WIDTHS = [5]
OVERSAMPLE = 8


def fit_line(font):
    """The game makes a line as high as the font size and puts the baseline at ascent / (ascent +
    descent) of it. Symbols draw in a box from 0 to one em, so only a line of exactly that box keeps
    them in the middle. With the font's own 1056 and 96 they stood 1/12 of their size too high."""
    em = font["head"].unitsPerEm
    hhea, os2 = font["hhea"], font["OS/2"]
    hhea.ascent, hhea.descent, hhea.lineGap = em, 0, 0
    os2.sTypoAscender, os2.sTypoDescender, os2.sTypoLineGap = em, 0, 0
    os2.usWinAscent, os2.usWinDescent = em, 0


def rename(font, name):
    for record in list(font["name"].names):
        if record.nameID in (1, 3, 4, 6, 16):
            font["name"].setName(name.replace(" ", "") if record.nameID == 6 else name, record.nameID, record.platformID, record.platEncID, record.langID)


def narrow(font):
    """An icon's text box is exactly as wide as the icon. The sign claims a little less, so that
    rounding never makes it too wide for its box, which the game would answer with dots. Nothing
    follows a sign, so its picture stays the same."""
    for glyph, (advance, bearing) in font["hmtx"].metrics.items():
        font["hmtx"].metrics[glyph] = (advance * 9 // 10, bearing)


def save(mask, path):
    image = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    image.putalpha(mask)
    image.save(path, format="TGA", compression=None)


def shape(radius, ring=0, size=None):
    size = size or 2 * radius
    big = Image.new("L", (size * OVERSAMPLE,) * 2, 0)
    draw = ImageDraw.Draw(big)
    edge = size * OVERSAMPLE - 1
    draw.rounded_rectangle((0, 0, edge, edge), radius * OVERSAMPLE, fill=255)
    if ring:
        inset = ring * OVERSAMPLE
        draw.rounded_rectangle((inset, inset, edge - inset, edge - inset), max(0, radius - ring) * OVERSAMPLE, fill=0)
    return big.resize((size, size), Image.BOX)


def corners():
    for old in (*SHAPES.glob("Round*.tga"), *SHAPES.glob("Ring*.tga")):
        old.unlink()
    for radius in RADII:
        save(shape(radius), SHAPES / f"Round{radius}.tga")
        for width in RING_WIDTHS + NEAR_WIDTHS:
            # Theme/Media.lua takes no wider line, because of CLEAR there.
            if width <= radius - 3:
                save(shape(radius, width), SHAPES / f"Ring{radius}-{width}.tga")


def window_shapes():
    # A ticked box: 18 dp with corners of 2, and the tick cut out of it.
    big = Image.new("L", (512, 512), 0)
    draw = ImageDraw.Draw(big)
    draw.rounded_rectangle((0, 0, 511, 511), 57, fill=255)
    points = [(112, 264), (212, 364), (400, 164)]
    draw.line(points, fill=0, width=57, joint="curve")
    save(big.resize((64, 64), Image.BOX), SHAPES / "Ticked.tga")
    # A round track. A tenth of its size thick, as the one of Material is.
    ring = Image.new("L", (2048, 2048), 0)
    draw = ImageDraw.Draw(ring)
    draw.ellipse((16, 16, 2031, 2031), fill=255)
    draw.ellipse((216, 216, 1831, 1831), fill=0)
    save(ring.resize((256, 256), Image.BOX), SHAPES / "Track.tga")


def small_circles():
    # For what is drawn small. The game takes no smaller copy of a picture by itself.
    for size in (32, 64, 128):
        big = Image.new("L", (size * 16,) * 2, 0)
        ImageDraw.Draw(big).ellipse((8, 8, size * 16 - 9, size * 16 - 9), fill=255)
        save(big.resize((size, size), Image.BOX), SHAPES / f"Circle{size}.tga")


def menu_signs():
    """The signs in the game's menus, 32 pixels because they are drawn at about 28."""
    def sign(name, paint):
        big = Image.new("L", (640, 640), 0)
        paint(ImageDraw.Draw(big))
        save(big.resize((32, 32), Image.BOX), SHAPES / f"Menu-{name}.tga")

    # Checkbox: 18 dp in a square of 20, corners and line of 2. Radio button: 20 dp, line 2, dot 10.
    box, corner = (32, 32, 607, 607), 64
    circle = (4, 4, 635, 635)

    def ticked(draw):
        draw.rounded_rectangle(box, corner, fill=255)
        draw.line([(150, 330), (265, 445), (490, 215)], fill=0, width=64, joint="curve")

    def ring(draw):
        draw.ellipse(circle, fill=255)
        draw.ellipse((68, 68, 571, 571), fill=0)

    def dot(draw):
        ring(draw)
        draw.ellipse((160, 160, 479, 479), fill=255)

    def empty(draw):
        draw.rounded_rectangle(box, corner, fill=255)
        draw.rounded_rectangle((96, 96, 543, 543), 1, fill=0)

    sign("Ticked", ticked)
    sign("Box", empty)
    sign("Ring", ring)
    sign("Dot", dot)
    sign("Line", lambda draw: draw.rectangle((0, 300, 639, 339), fill=255))
    # arrow_right of the Material icons: a triangle from 10,7 to 15,12 to 10,17 in 24.
    sign("Arrow", lambda draw: draw.polygon([(267, 187), (400, 320), (267, 453)], fill=255))


# Rim, face and the bar on it.
COINS = {"Gold": ("#B8860B", "#F2C14E", "#FFE7A6"), "Silver": ("#7C858C", "#C3CAD0", "#F1F4F6"), "Copper": ("#8F4A25", "#D0855A", "#F3BE9E")}


def coins():
    """Flat coins: a darker rim, the face, and an upright bar as the mark of a coin."""
    for name, (rim, face, mark) in COINS.items():
        big = Image.new("RGBA", (1024, 1024), rim + "00")
        draw = ImageDraw.Draw(big)
        draw.ellipse((32, 32, 991, 991), fill=rim)
        draw.ellipse((144, 144, 879, 879), fill=face)
        draw.rounded_rectangle((440, 320, 583, 703), 72, fill=mark)
        big.convert("RGBa").resize((32, 32), Image.BOX).convert("RGBA").save(SHAPES / f"Coin-{name}.tga", format="TGA", compression=None)


def fade():
    """A mask for pictures without an edge: full in the middle, nothing at the border."""
    def soft(at, near, far):
        t = max(0.0, min(1.0, min(at / near, (1 - at) / far)))
        return t * t * (3 - 2 * t)
    wide, high = 128, 256
    mask = Image.new("L", (wide, high))
    mask.putdata([round(255 * soft((x + 0.5) / wide - 0.5 / wide, 0.3, 0.3) * soft((y + 0.5) / high - 0.5 / high, 0.25, 0.2)) for y in range(high) for x in range(wide)])
    # Exactly nothing on the outermost pixels, so that the edge never shows.
    for x in range(wide):
        mask.putpixel((x, 0), 0), mask.putpixel((x, high - 1), 0)
    for y in range(high):
        mask.putpixel((0, y), 0), mask.putpixel((wide - 1, y), 0)
    save(mask, SHAPES / "Fade.tga")


def main(source):
    for folder in (FONTS, SHAPES, LICENSES):
        folder.mkdir(parents=True, exist_ok=True)

    for name, weight in (("Regular", 400), ("Medium", 500)):
        font = instantiateVariableFont(TTFont(source / "Roboto-VF.ttf"), {"wght": weight, "wdth": 100})
        rename(font, "Roboto " + name)
        font.save(FONTS / f"Roboto-{name}.ttf")

    codes = dict(line.split() for line in (source / "MaterialSymbolsRounded.codepoints").read_text().splitlines() if line)
    points = {icon: int(codes[icon], 16) for icon in ICONS}
    for name, fill in (("Outlined", 0), ("Filled", 1)):
        font = TTFont(source / "MaterialSymbolsRounded-VF.ttf")
        options = subset.Options(layout_features=[], glyph_names=False)
        cutter = subset.Subsetter(options)
        cutter.populate(unicodes=points.values())
        cutter.subset(font)
        font = instantiateVariableFont(font, {"FILL": fill, "GRAD": 0, "opsz": 24, "wght": 400})
        fit_line(font)
        rename(font, "TonalUI Icons " + name)
        narrow(font)
        font.save(FONTS / f"Icons-{name}.ttf")

    corners()
    fade()
    # Icons are 28 dp with corners of 4. The whole picture is stretched over the icon.
    save(shape(9, size=64), SHAPES / "IconShape.tga")
    # The map is 200 dp with corners of 16. This is stretched over it at every size.
    save(shape(20, size=256), SHAPES / "MapShape.tga")
    circle = Image.new("L", (2048, 2048), 0)
    # A clear edge, so nothing bleeds when the circle is used as a mask.
    ImageDraw.Draw(circle).ellipse((16, 16, 2031, 2031), fill=255)
    save(circle.resize((256, 256), Image.BOX), SHAPES / "Circle.tga")
    small_circles()
    coins()

    window_shapes()
    menu_signs()

    # The tail of a speech bubble: twice as wide as high, with a round tip.
    tail = Image.new("L", (512, 256), 0)
    draw = ImageDraw.Draw(tail)
    draw.polygon((16, 0, 496, 0, 284, 212, 228, 212), fill=255)
    draw.ellipse((216, 148, 296, 228), fill=255)
    save(tail.resize((32, 16), Image.BOX), SHAPES / "Tail.tga")

    # 128 wide: the casting shape starts 24 in, with room for the blur around it.
    shadow = Image.new("L", (128, 128), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((24, 24, 103, 103), 28, fill=255)
    save(shadow.filter(ImageFilter.GaussianBlur(8)), SHAPES / "Shadow.tga")

    # Addon list icon: three steps of one color, like a palette.
    icon = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    draw = ImageDraw.Draw(icon)
    for box, color in (((0, 0, 511, 511), (0, 78, 97, 255)), ((96, 96, 511, 511), (47, 131, 155, 255)), ((208, 208, 511, 511), (134, 209, 234, 255))):
        draw.rounded_rectangle(box, 144, fill=color)
    icon.resize((64, 64), Image.BOX).save(ROOT / "Media" / "Icon.tga", format="TGA", compression=None)

    shutil.copy(source / "OFL.txt", LICENSES / "Roboto-OFL.txt")
    shutil.copy(source / "Apache-icons.txt", LICENSES / "Apache-2.0.txt")

    lines = ["-- Made by Tools/make-media.py. Do not edit.", "local _, T = ...", "", "T.IconData = {"]
    for icon, point in sorted(points.items()):
        lines.append(f'\t{icon} = "' + "".join(f"\\{byte}" for byte in chr(point).encode("utf-8")) + '",')
    lines += ["}", "T.ShapeData = {", "\tradii = { " + ", ".join(map(str, RADII)) + " },", "\trings = { " + ", ".join(map(str, RING_WIDTHS)) + " },",
              "\tnear = { " + ", ".join(map(str, NEAR_WIDTHS)) + " },", "}", ""]
    (ROOT / "Theme" / "IconData.lua").write_text("\n".join(lines), newline="\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
