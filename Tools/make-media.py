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
swords tune volume_up warning wifi""".split()

# Radii in pixels. A file is exactly two corners wide, because the game shrinks the corners of one that is larger
# than the place it is drawn in. Files have to be a power of two. Anything between uses the next larger one, scaled down.
RADII = [4, 8, 16, 32, 64]
RING_WIDTHS = [1, 2, 3, 4, 6]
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
        font.save(FONTS / f"Icons-{name}.ttf")

    for old in (*SHAPES.glob("Round*.tga"), *SHAPES.glob("Ring*.tga")):
        old.unlink()
    for radius in RADII:
        save(shape(radius), SHAPES / f"Round{radius}.tga")
        for width in RING_WIDTHS:
            if width < radius:
                save(shape(radius, width), SHAPES / f"Ring{radius}-{width}.tga")
    # Icons are 28 dp with corners of 4. The whole picture is stretched over the icon.
    save(shape(9, size=64), SHAPES / "IconShape.tga")
    # The map is 200 dp with corners of 16. This is stretched over it at every size.
    save(shape(20, size=256), SHAPES / "MapShape.tga")
    circle = Image.new("L", (2048, 2048), 0)
    # A clear edge, so nothing bleeds when the circle is used as a mask.
    ImageDraw.Draw(circle).ellipse((16, 16, 2031, 2031), fill=255)
    save(circle.resize((256, 256), Image.BOX), SHAPES / "Circle.tga")

    window_shapes()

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
    lines += ["}", "T.ShapeData = {", "\tradii = { " + ", ".join(map(str, RADII)) + " },", "\trings = { " + ", ".join(map(str, RING_WIDTHS)) + " },", "}", ""]
    (ROOT / "Theme" / "IconData.lua").write_text("\n".join(lines), newline="\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
