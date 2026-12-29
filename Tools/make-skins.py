"""Draws the game's tooltip and the parts of the login screen in our look: python Tools/make-skins.py

For what no addon may touch: the tooltips of buffs, and everything before a character is in the world. Writes
to Extras/Interface (tooltip) and Extras/Login/Interface (login). Extras/Install pictures.bat copies them.

The places are those in the game's list of atlases. It has each sheet twice, for the modern game and with C60
in its name for this one, and does not say which one a screen takes, so both are written where all of a sheet is drawn.
"""
import importlib.util
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("bubble", HERE / "make-bubble.py")
bubble = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bubble)

EXTRAS = HERE.parent / "Extras"
MEDIA = HERE.parent / "Media"
TIPS = EXTRAS / "Interface" / "Tooltips"
LOGIN = EXTRAS / "Login" / "Interface"
FINE = 8

# The game multiplies the middle of a tooltip with a dark blue, and the middle of a box on the login screen
# with a dark grey. This is between the two that would make each of them grey. The edges are drawn in what comes out.
MIDDLE, TIP, FIELD = "EBEBAA", "151520", "1B1B13"
CARD, BUTTON, PRESSED, OFF = "1E2021", "2A2C2E", "3D4042", "1E2021"
PANEL = "151718"
LINE, EDGE, TEXT, FAINT = "5A6166", "4A5054", "E2E2E5", "6C7073"


def rgb(text):
    return tuple(bytes.fromhex(text))


def mask(size, draw):
    """Coverage of a shape. draw(d, s) paints it in white, s times as large."""
    big = Image.new("L", (size[0] * FINE, size[1] * FINE))
    draw(ImageDraw.Draw(big), FINE)
    return big.resize(size, Image.BOX)


def rounded(size, inset, radius, line=0):
    """A rounded box, or only its line."""
    def shape(more):
        def draw(d, s):
            i = (inset + more) * s
            d.rounded_rectangle((i, i, size[0] * s - 1 - i, size[1] * s - 1 - i), max(radius - more, 0) * s, fill=255)
        return mask(size, draw)
    return ImageChops.subtract(shape(0), shape(line)) if line else shape(0)


def paint(size, *layers):
    """Layers of (color, mask, share), from below. Clear pixels keep the first color."""
    image = Image.new("RGBA", size, rgb(layers[0][0]) + (0,))
    for color, cover, alpha in layers:
        # Where colors mix in 32 steps, so the 256 colors of a file are enough.
        steps = 31 if len(layers) > 1 else 255
        part = Image.new("RGBA", size, rgb(color) + (0,))
        part.putalpha(cover.point(lambda v, a=alpha: round(round(v / 255 * steps) / steps * 255 * a)))
        image = Image.alpha_composite(image, part)
    data = [p if p[3] else rgb(layers[0][0]) + (0,) for p in image.get_flattened_data()]
    image.putdata(data)
    return image


def put(sheet, piece, left, top):
    """With its own edge once more around it, for the smoothing."""
    w, h = piece.size
    for dx, dy, box in ((-1, 0, (0, 0, 1, h)), (w, 0, (w - 1, 0, w, h)), (0, -1, (0, 0, w, 1)), (0, h, (0, h - 1, w, h))):
        if 0 <= left + dx < sheet.width and 0 <= top + dy < sheet.height:
            sheet.paste(piece.crop(box), (left + dx, top + dy))
    sheet.paste(piece, (left, top))


def save(image, folder, name):
    folder.mkdir(parents=True, exist_ok=True)
    for tail in ("", "C60"):
        bubble.save(image, folder / f"{name}{tail}.blp")


def fewer(sheet):
    """A file holds 256 colors. The ones used most stay as they are, each other one becomes the nearest of them."""
    count = {}
    for p in sheet.get_flattened_data():
        count[p[:3]] = count.get(p[:3], 0) + 1
    if len(count) <= 256:
        return sheet
    kept = sorted(count, key=count.get, reverse=True)[:256]
    near = {c: min(kept, key=lambda k: sum((a - b) ** 2 for a, b in zip(c, k))) for c in count}
    result = Image.new("RGBA", sheet.size)
    result.putdata([near[p[:3]] + p[3:] for p in sheet.get_flattened_data()])
    return result


def nine(whole, cell, color, wide, high, corners, edges, sides, side_size):
    """The sheet of corners, top and bottom, and that of both sides, cut from a box."""
    size, middle = whole.width, whole.width // 2
    clear = rgb(color) + (0,)
    sheet, side = Image.new("RGBA", (wide, high), clear), Image.new("RGBA", side_size, clear)
    for (column, row), (left, top) in corners.items():
        x, y = column * (size - cell), row * (size - cell)
        put(sheet, whole.crop((x, y, x + cell, y + cell)), left, top)
    for row, top in edges.items():
        y = row * (size - cell)
        line = whole.crop((middle, y, middle + 1, y + cell))
        put(sheet, line.resize((wide, cell)), 0, top)
    for column, left in sides.items():
        x = column * (size - cell)
        line = whole.crop((x, middle, x + cell, middle + 1))
        put(side, line.resize((cell, side_size[1])), left, 0)
    return sheet, side


def plain_box(color, size):
    return Image.new("RGBA", size, rgb(color) + (255,))


def plain(color):
    return plain_box(color, (64, 64))


def tooltip():
    # Twice as fine as the game's, for large screens. The corner of 7 is all round.
    s = 2
    box = (64, 64)
    whole = paint(box, (TIP, rounded(box, 0, 7 * s), 1), (EDGE, rounded(box, 0, 7 * s, s), 1))
    sheet, side = nine(whole, 7 * s, TIP, 16 * s, 64 * s, {(0, 1): (s, 19 * s), (1, 1): (s, 28 * s), (0, 0): (s, 37 * s), (1, 0): (s, 46 * s)},
        {1: s, 0: 10 * s}, {0: s, 1: 10 * s}, (32 * s, 16 * s))
    save(sheet, TIPS, "UIFrameTooltip")
    save(side, TIPS, "UIFrameTooltipVertical")
    save(plain(MIDDLE), TIPS, "UIFrameTooltipBackground")


def fields():
    # The boxes for name and password. The game draws these edges a fifth darker.
    s = 2
    size = (128, 128)
    whole = paint(size, (FIELD, rounded(size, 3 * s, 8 * s), 1), ("8E959A", rounded(size, 3 * s, 8 * s, 1.5 * s), 1))
    sheet, side = nine(whole, 16 * s, FIELD, 32 * s, 128 * s, {(0, 1): (s, 37 * s), (1, 1): (s, 55 * s), (0, 0): (s, 73 * s), (1, 0): (s, 91 * s)},
        {1: s, 0: 19 * s}, {0: s, 1: 19 * s}, (64 * s, 16 * s))
    folder = LOGIN / "Glues" / "Common"
    save(sheet, folder, "UIFrameTooltipGlues")
    save(side, folder, "UIFrameTooltipGluesVertical")
    save(plain(MIDDLE), folder, "UIFrameTooltipGluesBackground")


def dialog():
    # A band of card color, the middle is a picture of its own.
    size = (512, 512)
    band = ImageChops.subtract(rounded(size, 4, 24), rounded(size, 36, 0))
    whole = paint(size, (CARD, band, 1), (LINE, rounded(size, 4, 24, 2), 1))
    sheet, side = nine(whole, 128, CARD, 256, 1024, {(0, 1): (1, 261), (1, 1): (1, 391), (0, 0): (1, 521), (1, 0): (1, 651)},
        {1: 1, 0: 131}, {0: 1, 1: 131}, (512, 128))
    folder = LOGIN / "FrameGeneral"
    save(sheet, folder, "UIFrameDiamondMetal2x")
    save(side, folder, "UIFrameDiamondMetalVertical2x")
    folder = LOGIN / "DialogFrame"
    folder.mkdir(parents=True, exist_ok=True)
    for name in ("UI-DialogBox-Background", "UI-DialogBox-Background-Dark"):
        bubble.save(plain(CARD), folder / f"{name}.blp")

    # Messages have a border in one piece, which the game cuts and stretches. Where it cuts is not in its
    # code, so all that is not flat is in the corners.
    for fine, tail in ((1, ""), (2, "2x")):
        box = (70 * fine, 70 * fine)
        sheet = Image.new("RGBA", (128 * fine, 128 * fine), rgb(CARD) + (0,))
        put(sheet, paint(box, (CARD, rounded(box, 3 * fine, 12 * fine), 1), (LINE, rounded(box, 3 * fine, 12 * fine, fine), 1)), 1, 1)
        save(sheet, folder, f"UIFrameDiamondMetalBorder{tail}")
    for name in ("UIFrameDialogBoxBackground", "UIFrameDialogBoxBackgroundDark"):
        bubble.save(plain(CARD), folder / f"{name}.blp")

    # The plate with the title, four times as fine as it is shown.
    size = (512, 156)
    plate = paint(size, (BUTTON, bar(size, 22, 3), 1), (LINE, ImageChops.subtract(bar(size, 22, 3), bar(size, 26, 7)), 1))
    sheet = Image.new("RGBA", (256, 512), rgb(BUTTON) + (0,))
    put(sheet, plate.crop((256, 0, 257, 156)).resize((256, 156)), 0, 1)
    put(sheet, plate.crop((0, 0, 128, 156)), 1, 159)
    put(sheet, plate.crop((384, 0, 512, 156)), 1, 317)
    save(sheet, LOGIN / "FrameGeneral", "UIFrameDiamondMetalHeader2x")


def bar(size, top, side):
    """A box with round ends, lower than its picture."""
    return mask(size, lambda d, s: d.rounded_rectangle((side * s, top * s, (size[0] - side) * s - 1, (size[1] - top) * s - 1), (size[1] - 2 * top) * s // 2, fill=255))


# In our font of signs, as Theme/IconData.lua has them.
CLOTHES, DELETE, LOCK, MAIL, SEARCH, SHOP, SOUND = 0xF19E, 0xE92E, 0xE899, 0xE159, 0xEF7A, 0xE8CC, 0xE050
CHAT, CHECK, CLOSE, FLAG, LEAVE, PALETTE, REDO, REFRESH = 0xE0C9, 0xE668, 0xE5CD, 0xF0C6, 0xE9BA, 0xE40A, 0xE15A, 0xF053
RESTORE, SETTINGS, SWAP, UNDO, ZOOM_IN, ZOOM_OUT = 0xE938, 0xE8B8, 0xE8D4, 0xE166, 0xE8FF, 0xE900

# Where the round buttons of each sheet are: normal, pressed, off and, only in the older one, under the pointer.
KINDS = ("", "Pressed", "Disabled", "Highlight")
OLD = {
    "Refresh": ((1, 1821), (131, 1691), (131, 1561), (261, 1561)), "Exit": ((261, 1041), (261, 1171), (1, 1171), (131, 1171)),
    "ArrowDown": ((295, 521), (1, 911), (295, 651), (295, 781)), "ArrowUpGlow": ((131, 911), (131, 1041), (261, 911), (1, 1041)),
    "Minus": ((1, 1301), (1, 1431), (131, 1301), (261, 1301)), "Plus": ((131, 1431), (1, 1691), (261, 1431), (1, 1561)),
}
NEW = {
    "Refresh": ((261, 1301), (131, 1301), (1, 1301)), "Exit": ((1, 911), (261, 911), (131, 911)),
    "ArrowDown": ((295, 391), (295, 651), (295, 521)), "ArrowUpGlow": ((1, 781), (261, 781), (131, 781)),
    "Minus": ((1, 1041), (261, 1041), (131, 1041)), "Plus": ((1, 1171), (261, 1171), (131, 1171)),
}
# Left, right and middle of the long button.
OLD_LONG = ((391, 911), (391, 1171), (391, 1041)), ((1, 521), (1, 781), (1, 651)), (1, 261, 131)
NEW_LONG = ((391, 781), (391, 1041), (391, 911)), ((1, 391), (1, 651), (1, 521)), (1, 261, 131)


def glyph(name):
    def draw(d, s):
        def line(*points):
            points = [(x * s, y * s) for x, y in points]
            d.line(points, fill=255, width=8 * s, joint="curve")
        if name == "Exit":
            line((46, 46), (82, 82))
            line((82, 46), (46, 82))
        elif name in ("Minus", "Plus"):
            line((40, 64), (88, 64))
            if name == "Plus":
                line((64, 40), (64, 88))
        elif name == "ArrowDown":
            line((42, 54), (64, 76), (86, 54))
        elif name == "ArrowUpGlow":
            line((42, 74), (64, 52), (86, 74))
        else:
            d.arc((40 * s, 40 * s, 88 * s, 88 * s), 40, 330, fill=255, width=8 * s)
            d.polygon([(x * s, y * s) for x, y in ((92, 36), (92, 62), (66, 62))], fill=255)
    return mask((128, 128), draw)


def button(size, kind, mark=None):
    cover, edge = rounded(size, 4, 60), rounded(size, 4, 60, 4)
    if kind == "Highlight" and not mark:
        # The game stretches this one with the button. Its ends are round so that they stay inside
        # Enter World (250 by 66), the shortest of the large buttons. On longer ones a sliver at each corner stays unlit.
        end = size[0] * 60 / size[1] * 66 / 250
        def draw(d, s):
            top, low = 4 * s, (size[1] - 4) * s - 1
            d.rectangle((end * s, top, (size[0] - end) * s, low), fill=255)
            d.ellipse((3 * s, top, 2 * end * s, low), fill=255)
            d.ellipse(((size[0] - 2 * end) * s, top, (size[0] - 3) * s, low), fill=255)
        return paint(size, ("FFFFFF", mask(size, draw), 0.1))
    if kind == "Highlight":
        return paint(size, ("FFFFFF", cover, 0.1))
    layers = [({"": BUTTON, "Pressed": PRESSED, "Disabled": OFF}[kind], cover, 0.7 if kind == "Disabled" else 1)]
    layers.append((LINE, edge, 0.5 if kind == "Disabled" else 1))
    if mark:
        layers.append((FAINT if kind == "Disabled" else TEXT, glyph(mark) if isinstance(mark, str) else mark, 1))
    return paint(size, *layers)


def buttons():
    folder = LOGIN / "Buttons"
    folder.mkdir(parents=True, exist_ok=True)
    for name, places, (lefts, rights, middles) in (("128RedButton", OLD, OLD_LONG), ("128RedButtonC60", NEW, NEW_LONG)):
        sheet = Image.new("RGBA", (512, 2048), rgb(BUTTON) + (0,))
        for i, kind in enumerate(KINDS[:3]):
            long = button((114 + 292, 128), kind)
            put(sheet, long.crop((0, 0, 114, 128)), *lefts[i])
            put(sheet, long.crop((114, 0, 406, 128)), *rights[i])
            put(sheet, long.crop((200, 0, 201, 128)).resize((512, 128)), 0, middles[i])
        if places is OLD:
            put(sheet, button((441, 128), "Highlight"), 1, 391)
        for name_, spots in places.items():
            for kind, spot in zip(KINDS, spots):
                put(sheet, button((128, 128), kind, name_), *spot)
        bubble.save(sheet, folder / f"{name}.blp")


def sign(code, size, across):
    """A letter of our font of signs, in the middle of a picture."""
    font = ImageFont.truetype(str(MEDIA / "Fonts" / "Icons-Filled.ttf"), across * 4)
    cover = Image.new("L", (size[0] * 4, size[1] * 4))
    # From the left end of its box: make-media.py makes the font narrower for the game, so by its middle a sign sits too far right.
    ImageDraw.Draw(cover).text((size[0] * 2 - across * 2, size[1] * 2), chr(code), font=font, fill=255, anchor="lm")
    return cover.resize(size, Image.BOX)


def eye(crossed):
    def draw(d, s):
        # Two bows that meet at the sides, and the iris between them.
        d.chord((26 * s, 40 * s, 102 * s, 116 * s), 200, 340, fill=255)
        d.chord((26 * s, 12 * s, 102 * s, 88 * s), 20, 160, fill=255)
        d.ellipse((50 * s, 50 * s, 78 * s, 78 * s), fill=0)
        d.ellipse((56 * s, 56 * s, 72 * s, 72 * s), fill=255)
        if crossed:
            d.line((42 * s, 34 * s, 94 * s, 86 * s), fill=0, width=8 * s)
            d.line((36 * s, 38 * s, 88 * s, 90 * s), fill=255, width=7 * s)
    return mask((128, 128), draw)


# name, left, top, width, height
PART2 = """
delete-disabled 1 131 128 128
delete-highlight 1 261 128 128
delete-pressed 131 1 128 128
delete 1 1 128 128
visibilityoff-disabled 131 261 128 128
visibilityoff-highlight 261 1 128 128
visibilityoff-pressed 261 131 128 128
visibilityoff 131 131 128 128
visibilityon-disabled 391 1 128 128
visibilityon-highlight 391 131 128 128
visibilityon-pressed 391 261 128 128
visibilityon 261 261 128 128
cart-add-highlight 1 391 89 117
cart-minus-highlight 131 391 89 117
shoppingcart-highlight 261 391 89 117
"""
PART2_NEW = """
delete 1 1 128 128
delete-disabled 131 1 128 128
delete-highlight 261 1 128 128
visibilityoff 1 131 128 128
visibilityoff-disabled 1 261 128 128
visibilityoff-pressed 131 131 128 128
visibilityon 261 131 128 128
visibilityon-disabled 131 261 128 128
visibilityon-pressed 261 261 128 128
"""


def table(text):
    for line in text.split("\n"):
        if line:
            name, *numbers = line.split()
            yield name, *map(int, numbers)


def more_buttons():
    signs = {"delete": sign(DELETE, (128, 128), 64), "visibilityon": eye(False), "visibilityoff": eye(True)}
    for name, wide, text in (("128RedButtonPart2", 1024, PART2), ("128RedButtonPart2C60", 512, PART2_NEW)):
        sheet = Image.new("RGBA", (wide, 512), rgb(BUTTON) + (0,))
        for piece, left, top, w, h in table(text):
            what, _, kind = piece.partition("-")
            if what in signs:
                put(sheet, button((w, h), kind.capitalize(), signs[what]), left, top)
            else:
                put(sheet, paint((w, h), ("FFFFFF", rounded((w, h), 8, 16), 0.1)), left, top)
        bubble.save(sheet, LOGIN / "Buttons" / f"{name}.blp")

    # The arrows that turn the character stand on these. The visible part is where the game's button takes clicks.
    size = (256, 256)
    sheet = Image.new("RGBA", (1024, 1024), rgb(BUTTON) + (0,))
    for color, top in ((PRESSED, 291), (BUTTON, 549)):
        put(sheet, paint(size, (color, rounded(size, 32, 96), 1), (LINE, rounded(size, 32, 96, 5), 1)), 1, top)
    size = (1022, 143)
    entry = paint(size, (PANEL, rounded(size, 4, 24), 1), (LINE, rounded(size, 4, 24, 3), 1))
    put(sheet, entry.crop((300, 0, 301, 143)).resize((1024, 143)), 0, 1)
    put(sheet, entry.crop((0, 0, 39, 143)), 938, 146)
    put(sheet, entry.crop((1022 - 935, 0, 1022, 143)), 1, 146)
    save(sheet, LOGIN / "Common", "CommonButtons")


# The character list and the bar at the top: left, top, width and height in the large sheet / in the small one.
CHARACTERS = """
button-card 1923 369 64 64 / 407 458 32 32
button-card-down-disabled 741 885 64 64 / 445 308 32 32
button-card-down-disabled-hover 741 951 64 64 / 445 342 32 32
button-card-hover 807 901 64 64 / 445 376 32 32
button-card-pressed 881 689 64 64 / 445 410 32 32
button-card-up-disabled 881 755 64 64 / 445 444 32 32
button-card-up-disabled-hover 881 821 64 64 / 445 478 32 32
card-all-bg 1923 247 120 120 / 285 450 60 60
card-drag 1289 247 632 190 / 647 125 316 95
card-glow 1373 1 656 214 / 689 1 328 107
card-selected 1 1 684 244 / 1 1 342 122
card-selected-hover 687 1 684 244 / 345 1 342 122
card-singles 1 247 642 200 / 1 125 321 100
card-singles-hover 645 247 642 200 / 324 125 321 100
divider 743 449 784 20 / 373 227 392 10
icon-arrowdown 881 887 64 64 / 487 266 32 32
icon-arrowdown-hover 881 953 64 64 / 487 300 32 32
icon-arrowdown-pressed 963 525 64 64 / 487 334 32 32
icon-arrowdown-pressed-hover 963 591 64 64 / 487 368 32 32
icon-arrowup 963 657 64 64 / 487 402 32 32
icon-arrowup-hover 963 723 64 64 / 487 436 32 32
icon-arrowup-pressed 963 789 64 64 / 487 470 32 32
icon-arrowup-pressed-hover 963 855 64 64 / 521 266 32 32
icon-faction-alliance 807 525 72 92 / 407 266 36 46
icon-faction-alliance-hover 807 619 72 92 / 407 314 36 46
icon-faction-alliance-selected 565 885 86 112 / 965 125 43 56
icon-faction-horde 807 713 72 92 / 407 362 36 46
icon-faction-horde-hover 807 807 72 92 / 407 410 36 46
icon-faction-horde-selected 653 885 86 112 / 347 450 43 56
listlauncher-bg 1 449 740 74 / 1 227 370 37
scroll-arrow-down 1403 217 32 22 / 689 110 16 12
scroll-arrow-up 1437 217 32 22 / 707 110 16 12
scrollbar-bg 887 471 20 40 / 1007 183 10 20
scrollbar 909 471 20 40 / 1007 205 10 20
searchbar 1989 369 48 48 / 373 239 24 24
icon-search 1373 217 28 28 / 474 239 14 14
tophud-bg-divider 2031 1 14 96 / 1010 125 7 48
tophud-bg-divider-dis 2031 99 14 96 / 265 332 7 48
tophud-bg-selected-divider 525 655 14 96 / 274 332 7 48
tophud-left-bg 1 525 280 128 / 1 266 140 64
tophud-left-dis-bg 1 655 280 128 / 1 332 140 64
tophud-left-hover 1 915 240 88 / 1 464 120 44
tophud-middle-bg 283 655 240 128 / 143 332 120 64
tophud-middle-dis-bg 283 785 240 128 / 143 398 120 64
tophud-middle-hover 283 915 240 88 / 143 464 120 44
tophud-right-bg 1 785 280 128 / 1 398 140 64
tophud-right-dis-bg 283 525 280 128 / 143 266 140 64
tophud-right-hover 565 525 240 88 / 285 266 120 44
tophud-selected-left 565 615 240 88 / 285 312 120 44
tophud-selected-middle 565 705 240 88 / 285 358 120 44
tophud-selected-right 565 795 240 88 / 285 404 120 44
iconshop 743 471 46 46 / 399 239 23 23
iconshop-dis 791 471 46 46 / 424 239 23 23
iconshop-hover 839 471 46 46 / 449 239 23 23
icon-notify-mail 881 525 80 80 / 445 266 40 40
icon-notify-mail-hover 881 607 80 80 / 965 183 40 40
"""


def emblem(name, size, high, dim=False):
    """Our sign of a faction, in few colors, as all of a sheet have to share 256."""
    art = Image.open(MEDIA / "Factions" / f"{name}-256.tga").convert("RGBA")
    art = art.crop(art.getchannel("A").getbbox())
    art = art.resize((round(art.width * high / art.height), high), Image.LANCZOS)
    cover, color = art.getchannel("A"), art.convert("RGB")
    if dim:
        color = ImageEnhance.Brightness(ImageEnhance.Color(color).enhance(0.5)).enhance(0.8)
    # Clear pixels count for nothing, so they get the color of the middle first.
    color = Image.composite(color, Image.new("RGB", art.size, color.resize((1, 1)).getpixel((0, 0))), cover.point(lambda v: 255 if v else 0))
    color = color.quantize(24 if dim else 48).convert("RGB")
    color.putalpha(cover)
    whole = Image.new("RGBA", size, color.getpixel((0, 0))[:3] + (0,))
    whole.paste(color, ((size[0] - art.width) // 2, (size[1] - high) // 2))
    return whole


def chevron(size, up, s):
    x, y, a, b = size[0] / 2, size[1] / 2, 5 * s, 2.5 * s * (-1 if up else 1)
    return mask(size, lambda d, f: d.line([(p * f, q * f) for p, q in ((x - a, y - b), (x, y + b), (x + a, y - b))], fill=255, width=round(2 * s * f), joint="curve"))


def nav(size, side, s):
    """A piece of the bar that hangs from the top edge of the screen, with the round corner at its own side."""
    w, h, low, edge, radius = size[0], size[1], 57 * s, 18 * s, 14 * s
    box = {"left": (edge, w * 2), "right": (-w, w - edge), "middle": (-w, w * 2)}[side]
    def shape(more):
        return mask(size, lambda d, f: d.rounded_rectangle(((box[0] + more) * f, -h * f, (box[1] - more) * f - 1, (low - more) * f - 1), (radius - more) * f, fill=255))
    return shape(0), ImageChops.subtract(shape(0), shape(s))


def moved(cover, x, y):
    result = Image.new("L", cover.size)
    result.paste(cover, (round(x), round(y)))
    return result


def badge(what, size, s, hover):
    """What lies beside a card: mail, a lock, or work going on. The game puts it over the left edge of the card, 28 out
    and 2 down, and draws disc and sign apart. In its picture both are moved to the middle of the gap between
    the edge of the list and the card (29 out to 2 in), at the height of the name."""
    x, y = 14.5 * s, 23 * s
    if what == "bg":
        disc = lambda r: mask(size, lambda d, f: d.ellipse(((x - r * s) * f, (y - r * s) * f, (x + r * s) * f - 1, (y + r * s) * f - 1), fill=255))
        if hover:
            return paint(size, ("FFFFFF", disc(12), 0.1))
        return paint(size, (BUTTON, disc(12), 1), (LINE, ImageChops.subtract(disc(12), disc(11)), 1))
    cover = sign({"mail": MAIL, "lock": LOCK, "inprogress": SETTINGS}[what], size, 16 * s)
    return paint(size, ("FFFFFF" if hover else TEXT, moved(cover, x - size[0] / 2, y - size[1] / 2), 1))


def older_piece(name, size, s):
    """What only the older sheet of the characters has: groups, empty places, services, and the choice of a game."""
    w, h = size
    hover, off, down = name.endswith("hover"), name.endswith("disabled"), name.endswith("pressed")
    mark = FAINT if off else "FFFFFF" if hover else "C6C6C9" if down else TEXT
    def cross(arm, upright=True):
        lines = stroke(size, ((w / 2 - arm * s, h / 2), (w / 2 + arm * s, h / 2)), 2 * s)
        return ImageChops.lighter(lines, stroke(size, ((w / 2, h / 2 - arm * s), (w / 2, h / 2 + arm * s)), 2 * s)) if upright else lines
    def circle(across, line=0):
        x, y = (w - across * s) / 2, (h - across * s) / 2
        return box(size, (x, y, x, y), across * s / 2, line * s)
    def fade(cover):
        """Clear at both ends."""
        ends = Image.new("L", (w, 1))
        ends.putdata([round(255 * min(1, 3 * min(x + 0.5, w - x - 0.5) / w)) for x in range(w)])
        return ImageChops.multiply(cover, ends.resize(size))
    if name.startswith("card-empty") or name in ("card-camp", "card-camp-hover"):
        layers = [(BUTTON if hover else PANEL, rounded(size, 2.5 * s, 12 * s), 1), (LINE, rounded(size, 2.5 * s, 12 * s, s), 0.5)]
        if "empty" in name:
            layers += [(FAINT, circle(62, 1), 0.5), (FAINT, cross(12), 1)]
        return paint(size, *layers)
    if name.startswith("icon-addcard"):
        return paint(size, (TEXT if name.endswith("glow") else LINE, circle(62, 1), 1), (TEXT if name.endswith("glow") else FAINT, cross(12), 1))
    if name.startswith("card-camp-bg"):
        if name.endswith("glow"):
            return paint(size, (TEXT, glow(rounded(size, 8 * s, 8 * s, 2 * s), 1.5 * s), 0.8))
        return paint(size, (CARD, rounded(size, 2 * s, 8 * s), 1), (LINE, rounded(size, 2 * s, 8 * s, s), 1))
    if name in ("card-glow-swap", "card-glow-fx"):
        return paint(size, (TEXT, glow(rounded(size, (8 if name.endswith("swap") else 17) * s, 12 * s, 3 * s), 2 * s), 0.8))
    if name.startswith("card-fx-spread"):
        return paint(size, (TEXT, ImageChops.multiply(rounded(size, 0, 12 * s), Image.radial_gradient("L").resize(size)), 0.3))
    if name == "icon-fx-plus":
        return paint(size, (TEXT, glow(ImageChops.lighter(circle(62, 2), cross(12)), 2 * s), 1))
    if name == "carddivider":
        return paint(size, (LINE, mask(size, lambda d, f: d.rectangle((0, (h - s) / 2 * f, w * f, (h + s) / 2 * f - 1), fill=255)), 1))
    if name.startswith(("icon-plus", "icon-minus")):
        return paint(size, (mark, cross(6, "plus" in name), 1))
    if name.startswith("button-collapseexpand"):
        if hover:
            return paint(size, ("FFFFFF", rounded(size, 3 * s, 6 * s), 0.1))
        layers = [(PRESSED if down else BUTTON, rounded(size, 3 * s, 6 * s), 0.7 if off else 1), (LINE, rounded(size, 3 * s, 6 * s, s), 0.5 if off else 1)]
        if off and "small" in name:
            layers.append((FAINT, chevron(size, "-up-" in name, s), 1))
        return paint(size, *layers)
    if name in ("listrealm-bg", "gamemode-txtbg"):
        return paint(size, (BUTTON, fade(Image.new("L", size, 255)), 0.85))
    if name == "namebg":
        return paint(size, (PANEL, fade(Image.linear_gradient("L").resize(size)), 0.7))
    if name == "icon-restorecharacter-pointer":
        arrow = mask(size, lambda d, f: d.polygon([(px * s * f, (h / 2 + py * s) * f) for px, py in ((27, -4), (31, 0), (27, 4))], fill=255))
        return paint(size, (TEXT, ImageChops.lighter(arrow, box(size, (26 * s, 8 * s, 7 * s, 8 * s), 0)), 1))
    if name == "gamemode-bg":
        return paint(size, (PANEL, rounded(size, 0, 8 * s), 1), (LINE, rounded(size, 0, 8 * s, s), 1))
    if name.startswith("gamemode-glw"):
        light = ImageOps.invert(Image.radial_gradient("L").resize((w, 2 * h)))
        return paint(size, (TEXT, light.crop((0, 0, w, h) if name.endswith("bottom") else (0, h, w, 2 * h)), 0.2))
    if name == "gamemode-selectarrow":
        return paint(size, (TEXT, chevron(size, False, 1.5 * s), 1))
    # The services for a character: another look, faction or race, and bringing one back.
    code = {"icon-appearancechange": PALETTE, "icon-factionchange": FLAG, "icon-racechange": SWAP, "icon-restorecharacter": RESTORE}[name.removesuffix("-hover")]
    return paint(size, (PRESSED if hover else BUTTON, circle(48), 1), (LINE, circle(48, 1), 1), (mark, sign(code, size, 24 * s), 1))


def character_piece(name, size, s):
    w, h = size
    hover = name.endswith("-hover")
    if name.startswith("tophud"):
        if "-line-" in name:
            return paint(size, (TEXT, box(size, (0, 2 * s, 0, 2 * s), 0), 1))
        if "divider" in name:
            line = mask(size, lambda d, f: d.rectangle(((w - s) / 2 * f, 14 * s * f, (w + s) / 2 * f - 1, 38 * s * f - 1), fill=255))
            return paint(size, (LINE, line, 0.5 if "dis" in name.split("-") else 1))
        if "selected" in name or hover:
            return paint(size, ("FFFFFF", rounded(size, 4 * s, h // 2 - 4 * s), 0.12))
        side = name.split("-")[1]
        body, line = nav(size, "middle" if side == "bg" else side, s)
        return paint(size, (CARD, body, 1), (LINE, line, 1))
    if name.startswith("card-selected"):
        body = rounded(size, 15 * s, 12 * s)
        if hover:
            return paint(size, ("FFFFFF", body, 0.08))
        # Not lighter, or the grey name of the place on it is hard to read.
        return paint(size, (BUTTON, body, 1), ("C6C6C9", rounded(size, 15 * s, 12 * s, 2 * s), 1))
    if name.startswith("card-singles"):
        body = rounded(size, 5 * s, 12 * s)
        if hover:
            return paint(size, ("FFFFFF", body, 0.08))
        return paint(size, (CARD, body, 1), (LINE, rounded(size, 5 * s, 12 * s, s), 1))
    if name == "card-drag":
        return paint(size, (PRESSED, rounded(size, 2 * s, 12 * s), 0.9), (LINE, rounded(size, 2 * s, 12 * s, s), 1))
    if name == "card-glow":
        soft = rounded(size, 8 * s, 12 * s, 3 * s).filter(ImageFilter.GaussianBlur(2 * s))
        return paint(size, (TEXT, soft, 0.8))
    if name == "card-all-bg":
        # Behind the news. The game keeps 14 at the sides, 11 at the top and 17 below when it stretches this.
        return paint(size, (CARD, rounded(size, 0, 12 * s), 1), (LINE, rounded(size, 0, 12 * s, s), 1))
    if name == "divider":
        return paint(size, (LINE, mask(size, lambda d, f: d.rectangle((0, (h / 2 - s / 2) * f, w * f, (h / 2 + s / 2) * f - 1), fill=255)), 1))
    if name.startswith("button-card"):
        if name == "button-card-hover" or name.endswith("disabled-hover"):
            return paint(size, ("FFFFFF", rounded(size, 3 * s, 13 * s), 0.1))
        off = "disabled" in name
        layers = [(PRESSED if "pressed" in name else BUTTON, rounded(size, 3 * s, 13 * s), 0.7 if off else 1), (LINE, rounded(size, 3 * s, 13 * s, s), 0.5 if off else 1)]
        if off:
            layers.append((FAINT, chevron(size, "-up-" in name, s), 1))
        return paint(size, *layers)
    if name.startswith("icon-notify"):
        return badge(name.split("-")[2], size, s, hover)
    if name.startswith("icon-arrow"):
        return paint(size, (FAINT if name.endswith("disabled") else "FFFFFF" if hover else TEXT, chevron(size, "arrowup" in name, s), 1))
    if name.startswith("scroll-arrow"):
        return paint(size, ("A9AFB3", chevron(size, name.endswith("up"), s), 1))
    if name.startswith("scrollbar"):
        bar_ = mask(size, lambda d, f: d.rounded_rectangle((3 * s * f, 0, (w - 3 * s) * f - 1, h * f - 1), 2 * s * f, fill=255))
        return paint(size, (LINE if name == "scrollbar" else BUTTON, bar_, 1))
    if name == "searchbar":
        # The game keeps 4 at each side when it stretches this, so that is as round as it can be. The fields for text are too.
        return paint(size, (CARD, rounded(size, 0, 4 * s), 1), (LINE, rounded(size, 0, 4 * s, s), 1))
    if name.startswith("icon-faction-"):
        return emblem("Horde" if "horde" in name else "Alliance", size, 38 * s, not (hover or name.endswith("selected")))
    if name == "listlauncher-bg":
        fade = Image.linear_gradient("L").rotate(90).resize(size)
        return paint(size, (CARD, ImageChops.multiply(rounded(size, 2 * s, h // 2), fade), 0.85))
    if not name.startswith(("icon-search", "iconshop")):
        return older_piece(name, size, s)
    code, across = {"icon-search": (SEARCH, 13), "iconshop": (SHOP, 20)}[name.removesuffix("-hover").removesuffix("-dis")]
    return paint(size, ("FFFFFF" if hover else FAINT if name.endswith("-dis") else "A9AFB3" if name == "icon-search" else TEXT, sign(code, size, across * s), 1))


# The sheet of the modern game, which this one takes for what the other lacks: the disc behind the mail is only here.
CHARACTERS_OLD = """
button-card 1797 1209 64 64 / 955 314 32 32
button-card-down-disabled 1863 1209 64 64 / 989 314 32 32
button-card-down-disabled-hover 1929 1209 64 64 / 692 537 32 32
button-card-hover 659 1291 64 64 / 726 537 32 32
button-card-pressed 659 1357 64 64 / 760 537 32 32
button-card-up-disabled 659 1423 64 64 / 794 537 32 32
button-card-up-disabled-hover 659 1489 64 64 / 828 537 32 32
button-collapseexpand 1903 621 68 68 / 947 409 34 34
button-collapseexpand-disabled 1973 621 68 68 / 983 409 34 34
button-collapseexpand-down-small-disabled 1987 987 58 58 / 993 181 29 29
button-collapseexpand-hover 807 1209 180 68 / 564 537 90 34
button-collapseexpand-pressed 1727 1209 68 68 / 656 537 34 34
button-collapseexpand-small 725 1935 58 58 / 317 956 29 29
button-collapseexpand-small-hover 791 1291 58 58 / 317 987 29 29
button-collapseexpand-small-pressed 791 1351 58 58 / 350 692 29 29
button-collapseexpand-up-small-disabled 791 1411 58 58 / 350 723 29 29
card-all-bg 1903 499 120 120 / 955 252 60 60
card-camp 1345 253 632 190 / 675 128 316 95
card-camp-bg 989 1209 80 80 / 734 639 40 40
card-camp-bg-glow 499 1291 108 108 / 936 576 54 54
card-camp-hover 1 499 632 190 / 1 252 316 95
card-drag 635 499 632 190 / 319 252 316 95
card-empty 1269 499 632 190 / 637 252 316 95
card-empty-hover 1 691 632 190 / 1 349 316 95
card-fx-spreada 635 691 624 182 / 319 349 312 91
card-fx-spreadb 1261 691 624 182 / 633 349 312 91
card-glow 1381 1 656 214 / 693 1 328 107
card-glow-fx 1 1 692 250 / 1 1 346 125
card-glow-swap 687 253 656 214 / 345 128 328 107
card-selected 695 1 684 244 / 349 1 342 122
card-selected-hover 1 253 684 244 / 1 128 342 122
card-singles 1 883 620 178 / 1 446 310 89
card-singles-hover 623 883 620 178 / 313 446 310 89
carddivider 687 483 649 5 / 693 110 325 3
divider 807 1187 784 20 / 625 499 392 10
gamemode-bg 159 1887 154 154 / 192 852 77 77
gamemode-glw-bottom 1 1063 378 192 / 1 537 189 96
gamemode-glw-top 1 1701 302 106 / 1 860 151 53
gamemode-selectarrow 1907 883 100 100 / 957 446 50 50
gamemode-txtbg 1 1809 326 76 / 1 915 163 38
icon-addcard 1887 691 156 156 / 192 692 78 78
icon-addcard-glow 1 1887 156 156 / 192 772 78 78
icon-appearancechange 253 1257 116 116 / 947 349 58 58
icon-appearancechange-hover 253 1375 116 116 / 128 635 58 58
icon-arrowdown 659 1555 64 64 / 862 537 32 32
icon-arrowdown-disabled 725 1357 64 64 / 272 986 32 32
icon-arrowdown-hover 659 1621 64 64 / 896 537 32 32
icon-arrowdown-pressed 659 1687 64 64 / 930 537 32 32
icon-arrowdown-pressed-hover 659 1753 64 64 / 964 537 32 32
icon-arrowdown-small 791 1471 58 58 / 350 754 29 29
icon-arrowdown-small-hover 791 1531 58 58 / 350 785 29 29
icon-arrowdown-small-pressed 791 1591 58 58 / 350 816 29 29
icon-arrowup 659 1819 64 64 / 272 850 32 32
icon-arrowup-hover 659 1885 64 64 / 272 884 32 32
icon-arrowup-pressed 659 1951 64 64 / 272 918 32 32
icon-arrowup-pressed-hover 725 1291 64 64 / 272 952 32 32
icon-arrowup-small 791 1651 58 58 / 350 847 29 29
icon-arrowup-small-hover 791 1711 58 58 / 350 878 29 29
icon-arrowup-small-pressed 791 1771 58 58 / 350 909 29 29
icon-faction-alliance 305 1701 72 92 / 154 860 36 46
icon-faction-alliance-hover 499 1629 72 92 / 620 639 36 46
icon-faction-alliance-selected 499 1401 86 112 / 272 692 43 56
icon-faction-horde 499 1723 72 92 / 658 639 36 46
icon-faction-horde-hover 499 1817 72 92 / 696 639 36 46
icon-faction-horde-selected 499 1515 86 112 / 272 750 43 56
icon-factionchange 381 1291 116 116 / 128 695 58 58
icon-factionchange-hover 381 1409 116 116 / 1 955 58 58
icon-fx-plus 1 1257 250 250 / 1 635 125 125
icon-minus 725 1423 62 62 / 317 692 31 31
icon-minus-disabled 725 1487 62 62 / 317 725 31 31
icon-minus-hover 725 1551 62 62 / 317 758 31 31
icon-minus-pressed 725 1615 62 62 / 317 791 31 31
icon-notify-bg 1071 1209 80 80 / 776 639 40 40
icon-notify-bg-hover 1153 1209 80 80 / 818 639 40 40
icon-notify-inprogress 1235 1209 80 80 / 860 639 40 40
icon-notify-inprogress-hover 1317 1209 80 80 / 902 639 40 40
icon-notify-lock 1399 1209 80 80 / 944 639 40 40
icon-notify-lock-hover 1481 1209 80 80 / 228 931 40 40
icon-notify-mail 1563 1209 80 80 / 228 973 40 40
icon-notify-mail-hover 1645 1209 80 80 / 272 808 40 40
icon-plus 725 1679 62 62 / 317 824 31 31
icon-plus-disabled 725 1743 62 62 / 317 857 31 31
icon-plus-hover 725 1807 62 62 / 317 890 31 31
icon-plus-pressed 725 1871 62 62 / 317 923 31 31
icon-racechange 381 1527 116 116 / 61 955 58 58
icon-racechange-hover 381 1645 116 116 / 121 955 58 58
icon-restorecharacter 381 1763 116 116 / 816 576 58 58
icon-restorecharacter-hover 381 1881 116 116 / 876 576 58 58
icon-restorecharacter-pointer 1979 253 68 172 / 192 931 34 86
icon-search 1887 849 28 28 / 1007 371 14 14
iconshop 1959 445 46 46 / 958 225 24 24
iconshop-dis 329 1809 46 46 / 984 225 24 24
iconshop-hover 315 1991 46 46 / 166 915 24 24
listlauncher-bg 1245 987 740 74 / 192 537 370 37
listrealm-bg 1345 445 562 46 / 675 225 281 23
namebg 381 1063 388 122 / 192 576 194 61
scroll-arrow-down 1917 849 32 22 / 1007 387 16 12
scroll-arrow-up 1951 849 32 22 / 625 519 16 12
scrollbar 2007 445 20 40 / 1010 225 10 20
scrollbar-bg 2025 499 20 40 / 1007 349 10 20
searchbar 1909 445 48 48 / 998 537 24 24
tophud-bg 1245 883 660 102 / 625 446 330 51
tophud-bg-divider 2039 1 4 88 / 1017 252 2 44
tophud-bg-divider-dis 2039 91 4 88 / 1021 252 2 44
tophud-left-bg 771 1063 424 102 / 388 576 212 51
tophud-left-dis-bg 1197 1063 424 102 / 602 576 212 51
tophud-middle-bg 315 1887 60 102 / 993 128 30 51
tophud-middle-dis-bg 499 1911 60 102 / 992 576 30 51
tophud-right-bg 1623 1063 424 102 / 192 639 212 51
tophud-right-dis-bg 381 1187 424 102 / 406 639 212 51
tophud-selected-left 1 1509 362 94 / 1 762 181 47
tophud-selected-line-left 1381 217 350 12 / 693 115 175 6
tophud-selected-line-middle 687 469 348 12 / 625 511 174 6
tophud-selected-line-right 1381 231 350 12 / 345 237 175 6
tophud-selected-middle 609 1291 48 94 / 986 639 24 47
tophud-selected-right 1 1605 362 94 / 1 811 181 47
"""


def characters():
    folder = LOGIN / "Glues" / "CharacterSelect"
    folder.mkdir(parents=True, exist_ok=True)
    for text, wide, high, tail in ((CHARACTERS, 1024, 512, "C60"), (CHARACTERS_OLD, 1024, 1024, "")):
        large, small = Image.new("RGBA", (wide * 2, high * 2), rgb(CARD) + (0,)), Image.new("RGBA", (wide, high), rgb(CARD) + (0,))
        for line in text.strip().split("\n"):
            first, second = line.split(" / ")
            for sheet, place, s in ((large, first, 2), (small, first.split()[0] + " " + second, 1)):
                name, left, top, w, h = next(table(place))
                put(sheet, character_piece(name, (w, h), s), left, top)
        bubble.save(fewer(large), folder / f"UICharacterSelectGlues2x{tail}.blp")
        bubble.save(fewer(small), folder / f"UICharacterSelectGlues{tail}.blp")


# The button that folds the news away: left and top in the large sheet / in the small one, of this game and of the modern one.
FOLD = """
down 181 1 / 1 1
down-disabled 1 1 / 1 32
down-pressed 1 61 / 32 1
hover 61 1 / 32 32
up 61 61 / 63 1
up-disabled 121 1 / 63 32
up-pressed 121 61 / 94 1
"""
FOLD_OLD = """
down 1 1 / 1 1
down-disabled 1 61 / 1 32
down-pressed 61 1 / 32 1
hover 181 1 / 94 1
up 61 61 / 32 32
up-disabled 121 1 / 63 1
up-pressed 121 61 / 63 32
"""


def folds():
    for text, tail in ((FOLD, "C60"), (FOLD_OLD, "")):
        for s, wide in ((2, "2x"), (1, "")):
            sheet, size = Image.new("RGBA", (128 * s, 64 * s), rgb(BUTTON) + (0,)), (29 * s, 29 * s)
            for line in text.strip().split("\n"):
                name, *places = line.replace(" /", "").split()
                left, top = map(int, places[:2] if s == 2 else places[2:])
                off, down = name.endswith("disabled"), name.endswith("pressed")
                layers = [(PRESSED if down else BUTTON, rounded(size, s, 14 * s), 0.7 if off else 1), (LINE, rounded(size, s, 14 * s, s), 0.5 if off else 1)]
                layers.append((FAINT if off else TEXT, chevron(size, name.startswith("up"), s), 1))
                put(sheet, paint(size, ("FFFFFF", rounded(size, s, 14 * s), 0.1)) if name == "hover" else paint(size, *layers), left, top)
            bubble.save(sheet, LOGIN / "Common" / f"CommonButtonAssets{wide}{tail}.blp")


# Signs in one size: arrows in texts and on buttons, turning, zooming, ticks. The game uses them in the world as well.
SIGNS = """
backarrow 1 1 256 256
backarrow-disable 1 259 256 256
chatlink 103 775 50 50
chatlink-disable 155 775 50 50
checkmark 1 517 256 256
checkmark-yellow 259 1 256 256
exit 259 259 256 256
forwardarrow 259 517 256 256
forwardarrow-disable 517 1 256 256
offscreen 517 259 256 256
redx 517 517 256 256
rotateleft 1 775 100 100
rotateright 1 877 100 100
search 1033 259 256 256
speak 775 1 256 256
undo 775 259 256 256
yellowx 1 979 18 18
yellowx-down 1 999 18 18
zoomin 775 517 256 256
zoomin-disable 1033 1 256 256
zoomout 1291 1 256 256
zoomout-disable 1549 1 256 256
"""


def signs():
    sheet = Image.new("RGBA", (2048, 1024), rgb(TEXT) + (0,))
    codes = {"chatlink": CHAT, "checkmark": CHECK, "exit": LEAVE, "redx": CLOSE, "rotateleft": UNDO, "rotateright": REDO, "search": SEARCH,
        "speak": CHAT, "undo": REFRESH, "yellowx": CLOSE, "zoomin": ZOOM_IN, "zoomout": ZOOM_OUT}
    for name, left, top, w, h in table(SIGNS):
        what, _, kind = name.partition("-")
        # A tick and a cross keep the colors that say yes and no.
        color = FAINT if kind == "disable" else "A9AFB3" if kind == "down" else {"checkmark": "6FCF7C", "redx": "E46962"}.get(name, TEXT)
        if what.endswith("arrow"):
            # The game shows these 8 wide and 13 high, so they are drawn like that and then stretched.
            x, d = (6.2, -4) if what == "forwardarrow" else (1.8, 4)
            cover = stroke((8 * 32, 13 * 32), [(a * 32, b * 32) for a, b in ((x + d, 2.5), (x, 6.5), (x + d, 10.5))], 1.6 * 32).resize((w, h), Image.LANCZOS)
        elif what == "offscreen":
            # Alone in the world and turned by the game, so it is filled.
            cover = mask((w, h), lambda d, f: d.polygon([(x * f, y * f) for x, y in ((74, 128), (188, 32), (188, 224))], fill=255))
        else:
            cover = sign(codes[what], (w, h), w)
        put(sheet, paint((w, h), (color, cover, 1)), left, top)
    bubble.save(fewer(sheet), LOGIN / "Common" / "CommonIcons.blp")


def panels():
    """The bronze frame around the characters and the choices for a new one. Its brackets in the corners stay empty."""
    folder = LOGIN / "Glues"
    for s, tail in ((2, "2x"), (1, "")):
        sheet = Image.new("RGBA", (256 * s, 128 * s), rgb(PANEL) + (0,))
        size = (80 * s, 80 * s)
        # Where the bronze was. The corner is just round enough to cover that of the background.
        body = rounded(size, 7 * s, 10 * s)
        band = ImageChops.subtract(body, rounded(size, 17 * s, 0))
        put(sheet, paint(size, (PANEL, band, 1), (LINE, rounded(size, 7 * s, 10 * s, s), 1)), 1, 1)
        fade = Image.linear_gradient("L").resize((64 * s, 32 * s))
        put(sheet, paint(fade.size, (PANEL, fade, 1)), 1, 80 * s + 3)
        put(sheet, paint(fade.size, (PANEL, ImageOps.flip(fade), 1)), 80 * s + 3, 1)
        bubble.save(sheet, folder / f"UIFrameHeavyBronze{tail}C60.blp")
        bubble.save(plain(PANEL), folder / f"UIFrameHeavyBronzeBackground{tail}C60.blp")


def boxes():
    size = (64, 64)
    box, edge = rounded(size, 13, 6), rounded(size, 13, 6, 4)
    tick = mask(size, lambda d, s: d.line([(x * s, y * s) for x, y in ((21, 33), (29, 41), (44, 24))], fill=255, width=5 * s, joint="curve"))
    ring = rounded(size, 2, 30)
    for name, layers in {
        "Up": ((CARD, box, 0.9), ("A9AFB3", edge, 1)),
        "Down": ((PRESSED, box, 1), ("A9AFB3", edge, 1)),
        "Highlight": (("FFFFFF", ring, 0.1),),
        # Only the tick, as the game also puts it where there is no box.
        "Check": ((TEXT, tick, 1),),
        "Check-Disabled": ((FAINT, tick, 1),),
    }.items():
        bubble.save(paint(size, *layers), LOGIN / "Buttons" / f"UI-CheckBox-{name}.blp")


# Name, left, top, width and height in the sheets for dropdowns, forms and scrollbars.
DROPS = """
a-button 241 345 54 54
a-button-disabled 241 401 54 54
a-button-disabled-shadowless 241 457 54 54
a-button-hover 297 345 54 54
a-button-hover-shadowless 297 401 54 54
a-button-open 297 457 54 54
a-button-open-shadowless 353 345 54 54
a-button-pressed 409 345 54 54
a-button-pressed-shadowless 353 401 54 54
a-button-pressedhover 353 457 54 54
a-button-pressedhover-shadowless 409 401 54 54
a-button-shadowless 409 457 54 54
b-button 1 183 194 52
b-button-disabled 197 183 194 52
b-button-hover 1 237 194 52
b-button-open 197 237 194 52
b-button-pressed 1 291 194 52
b-button-pressedhover 197 291 194 52
bg 183 1 136 136
c-bg 1 1 180 180
c-button 431 1 78 78
c-button-disabled 321 85 78 78
c-button-hover-1 401 85 78 78
c-button-hover-2 1 345 78 78
c-button-hover-arrow 183 139 24 10
c-button-open 1 425 78 78
c-button-pressed-1 81 345 78 78
c-button-pressed-2 81 425 78 78
c-button-pressedhover-1 161 345 78 78
c-button-pressedhover-2 161 425 78 78
textholder 321 1 108 82
"""
DROPS_SMALL = """
a-button 1 1 27 27
a-button-disabled 1 59 27 27
a-button-disabled-shadowless 30 1 27 27
a-button-hover 30 59 27 27
a-button-hover-shadowless 1 30 27 27
a-button-open 1 88 27 27
a-button-open-shadowless 30 30 27 27
a-button-pressed 30 88 27 27
a-button-pressed-shadowless 59 59 27 27
a-button-pressedhover 59 30 27 27
a-button-pressedhover-shadowless 59 1 27 27
a-button-shadowless 59 88 27 27
b-button 88 1 97 26
b-button-disabled 187 1 97 26
b-button-hover 286 1 97 26
b-button-open 385 1 97 26
b-button-pressed 88 29 97 26
b-button-pressedhover 88 57 97 26
bg 187 29 68 68
c-bg 339 29 90 90
c-button 144 85 39 39
c-button-disabled 257 70 39 39
c-button-hover-1 257 29 39 39
c-button-hover-2 298 70 39 39
c-button-hover-arrow 1 117 12 5
c-button-open 298 29 39 39
c-button-pressed-1 472 29 39 39
c-button-pressed-2 431 70 39 39
c-button-pressedhover-1 431 29 39 39
c-button-pressedhover-2 472 70 39 39
textholder 88 85 54 41
"""
FORMS = """
input-left 237 67 38 108
input-middle 277 67 1 108
radiobutton-circle 1 67 116 116
radiobutton-dot 119 67 116 116
slider-thumb 327 1 48 48
slider-track 1 1 324 64
"""
SCROLL = """
arrow-bottom 31 52 17 11
arrow-bottom-down 50 1 17 11
arrow-bottom-over 69 1 17 11
arrow-returntobottom 31 1 17 15
arrow-returntobottom-down 31 18 17 15
arrow-returntobottom-over 31 35 17 15
arrow-top 88 1 17 11
arrow-top-over 107 1 17 11
thumb-bottom 1 1 8 36
thumb-bottom-down 11 1 8 36
thumb-bottom-over 21 1 8 36
thumb-top 1 39 8 8
thumb-top-down 1 49 8 8
thumb-top-over 11 39 8 8
track-bottom 11 49 8 8
track-top 21 39 8 8
arrow-top-down 50 14 17 11
"""
SCROLL_SMALL = """
arrow-bottom 1 18 17 11
arrow-bottom-down 20 18 17 11
arrow-bottom-over 39 18 17 11
arrow-returntobottom 1 1 17 15
arrow-returntobottom-down 20 1 17 15
arrow-returntobottom-over 39 1 17 15
arrow-top 1 31 17 11
arrow-top-down 1 44 17 11
arrow-top-over 20 31 17 11
thumb-bottom 39 31 8 8
thumb-bottom-down 49 31 8 8
thumb-bottom-over 20 44 8 8
thumb-top 20 54 8 8
thumb-top-down 30 44 8 8
thumb-top-over 30 54 8 8
track-bottom 40 44 8 8
track-top 40 54 8 8
"""

def box(size, inset, radius, line=0):
    """A rounded box with its own distance from the left, top, right and bottom, or only its line."""
    l, t, r, b = inset
    def shape(more):
        return mask(size, lambda d, f: d.rounded_rectangle(((l + more) * f, (t + more) * f, (size[0] - r - more) * f - 1, (size[1] - b - more) * f - 1),
            max(radius - more, 0) * f, fill=255))
    return ImageChops.subtract(shape(0), shape(line)) if line else shape(0)


def stroke(size, points, width):
    return mask(size, lambda d, f: d.line([(x * f, y * f) for x, y in points], fill=255, width=round(width * f), joint="curve"))


def scroll_piece(name, size):
    w, h = size
    kind = name.rsplit("-", 1)[1]
    if name.startswith("arrow"):
        color = {"over": "FFFFFF", "down": "8E959A"}.get(kind, "C6C6C9")
        up = name.startswith("arrow-top")
        middle, b = (h - 4 if "return" in name else h) / 2, -2.5 if up else 2.5
        cover = stroke(size, ((w / 2 - 5, middle - b), (w / 2, middle + b), (w / 2 + 5, middle - b)), 2)
        if "return" in name:
            cover = ImageChops.lighter(cover, stroke(size, ((w / 2 - 5, h - 2), (w / 2 + 5, h - 2)), 2))
        return paint(size, (color, cover, 1))
    # Half as wide as its picture. The ends that touch the middle are straight.
    color = BUTTON if name.startswith("track") else {"over": "C6C6C9", "down": TEXT}.get(kind, "8E959A")
    inset = (2, 0, 2, -8) if "-top" in name else (2, -8, 2, 0) if "-bottom" in name else (2, -8, 2, -8)
    return paint(size, (color, box(size, inset, 2), 1))


def scrollbars():
    folder = LOGIN / "Buttons"
    for small, text, wide, thumb in (("", SCROLL, 128, 515), ("Small", SCROLL_SMALL, 64, 715)):
        sheet = Image.new("RGBA", (wide, 64), rgb(BUTTON) + (0,))
        for name, left, top, w, h in table(text):
            put(sheet, scroll_piece(name, (w, h)), left, top)
        bubble.save(sheet, folder / f"MinimalScrollBar{small}ProportionalC60.blp")
        sheet = Image.new("RGBA", (64, 1024), rgb(BUTTON) + (0,))
        put(sheet, scroll_piece("track-middle", (8, 1024)), 1, 0)
        for name, left in (("thumb-middle", 11), ("thumb-middle-down", 21), ("thumb-middle-over", 31)):
            put(sheet, scroll_piece(name, (8, thumb)), left, 1)
        bubble.save(sheet, folder / f"MinimalScrollBar{small}VerticalC60.blp")


def dropdown_piece(name, size, s):
    w, h = size
    def part(l, t, r, b):
        return l * s, t * s, r * s, b * s
    off, hover, down = "disabled" in name, "hover" in name, "pressed" in name or "open" in name
    if name == "c-button-hover-arrow":
        return paint(size, (TEXT, mask(size, lambda d, f: d.polygon(((0, 0), (w * f, 0), (w * f / 2, h * f)), fill=255)), 1))
    if name in ("bg", "c-bg"):
        inset = part(9, 6, 9, 12) if name == "bg" else part(16.5, 11.5, 16.5, 21.5)
        return paint(size, (CARD, box(size, inset, 7 * s), 1), (LINE, box(size, inset, 7 * s, s), 1))
    if name == "textholder":
        inset = part(8, 7, 8, 9.5)
        return paint(size, (PANEL, box(size, inset, 4 * s), 1), (LINE, box(size, inset, 4 * s, s), 1))
    mark = FAINT if off else "FFFFFF" if hover else "C6C6C9"
    if name.startswith("a-"):
        # It lies on the end of the text's own box, so it is only the arrow, and a circle under the pointer.
        x, y = w / 2, 10.25 * s
        layers = [(mark, stroke(size, ((x - 4 * s, y - 2 * s), (x, y + 2 * s), (x + 4 * s, y - 2 * s)), 2 * s), 1)]
        if hover or down:
            layers.insert(0, (PRESSED, mask(size, lambda d, f: d.ellipse(((x - 8.5 * s) * f, (y - 8.5 * s) * f, (x + 8.5 * s) * f - 1, (y + 8.5 * s) * f - 1), fill=255)), 1))
        return paint(size, *layers)
    inset = part(4, 4, 4, 4.5) if name.startswith("b-") else part(7, 7.5, 7, 7.5)
    layers = [(OFF if off else PRESSED if hover or down else BUTTON, box(size, inset, 4 * s), 1), (LINE, box(size, inset, 4 * s, s), 0.5 if off else 1)]
    if name.startswith("b-"):
        x, y = w - 14 * s, h / 2
        layers.append((mark, stroke(size, ((x - 2 * s, y - 4 * s), (x + 2 * s, y), (x - 2 * s, y + 4 * s)), 2 * s), 1))
    return paint(size, *layers)


def dropdowns():
    for text, size, s, tail in ((DROPS, (512, 512), 2, "2x"), (DROPS_SMALL, (512, 128), 1, "")):
        sheet = Image.new("RGBA", size, rgb(BUTTON) + (0,))
        for name, left, top, w, h in table(text):
            put(sheet, dropdown_piece(name, (w, h), s), left, top)
        bubble.save(sheet, LOGIN / "Common" / f"CommonDropdown{tail}C60.blp")


def forms():
    sheet = Image.new("RGBA", (512, 256), rgb(BUTTON) + (0,))
    for name, left, top, w, h in table(FORMS):
        size = (w, h)
        if name.startswith("input"):
            whole = (128, h)
            piece = paint(whole, (PANEL, box(whole, (14, 14, 14, 14), 12), 1), (LINE, box(whole, (14, 14, 14, 14), 12, 3), 1))
            piece = piece.crop((0, 0, w, h) if name == "input-left" else (64, 0, 65, h))
        elif name == "radiobutton-circle":
            piece = paint(size, (CARD, rounded(size, 10, 48), 1), ("A9AFB3", rounded(size, 10, 48, 8), 1))
        elif name == "radiobutton-dot":
            piece = paint(size, (TEXT, rounded(size, 32, 26), 1))
        elif name == "slider-thumb":
            piece = paint(size, (TEXT, rounded(size, 9, 15), 1))
        else:
            piece = paint(size, (LINE, box(size, (24, 29, 24, 29), 3), 1))
        put(sheet, piece, left, top)
    bubble.save(sheet, LOGIN / "Common" / "CommonForms.blp")


def tabs():
    """The tabs under the window with the realms. They hang from its edge, so only the lower corners are round."""
    def cut(h, chosen):
        size = (128, h)
        inset, color = (4, -16, 8, 7), PRESSED if chosen else CARD
        layers = [(color, box(size, inset, 8), 1), (LINE, box(size, inset, 8, 1), 1)]
        if chosen:
            layers.append((TEXT, box(size, (12, h - 10, 16, 7), 1), 1))
        whole = paint(size, *layers)
        return whole.crop((0, 0, 35, h)), whole.crop((91, 0, 128, h)), whole.crop((64, 0, 65, h)).resize((64, h))
    for tail, high, places in (("C60", 128, ((36, False, 77, 39, 1),)), ("", 256, ((42, True, 127, 83, 1), (36, False, 209, 171, 45)))):
        sheet = Image.new("RGBA", (64, high), rgb(CARD) + (0,))
        for h, chosen, left, right, middle in places:
            for piece, x, y in zip(cut(h, chosen), (1, 1, 0), (left, right, middle)):
                put(sheet, piece, x, y)
        bubble.save(sheet, LOGIN / "FrameGeneral" / f"UIFrameTabs{tail}.blp")


def realms():
    size = (640, 512)
    inset = (6, 8, 47, 13)
    divider = mask(size, lambda d, f: d.rectangle((7 * f, 467 * f, 592 * f - 1, 468 * f - 1), fill=255))
    whole = paint(size, (PANEL, box(size, inset, 12), 1), (LINE, box(size, inset, 12, 1), 1), (LINE, divider, 0.5))
    for name, x, y, w in (("TopLeft", 0, 0, 256), ("Top", 256, 0, 256), ("TopRight", 512, 0, 128), ("BotLeft", 0, 256, 256), ("Bottom", 256, 256, 256), ("BotRight", 512, 256, 128)):
        path = LOGIN / "HelpFrame" / f"HelpFrame-{name}.blp"
        path.parent.mkdir(parents=True, exist_ok=True)
        bubble.save(whole.crop((x, y, x + w, y + 256)), path)

    # The head of each column, of which only the upper part shows, and the arrow in it.
    size = (64, 32)
    folder = LOGIN / "FriendsFrame"
    folder.mkdir(parents=True, exist_ok=True)
    bubble.save(paint(size, (BUTTON, box(size, (0, 0, 3, 9), 4), 1)), folder / "WhoFrame-ColumnTabs.blp")
    size = (16, 8)
    bubble.save(paint(size, (TEXT, stroke(size, ((1.5, 2.5), (4.5, 5.5), (7.5, 2.5)), 1.5), 1)), LOGIN / "Buttons" / "UI-SortArrow.blp")

    # Both are added to what is below them, so black is nothing. The game colors the second one.
    for folder, name, size, color, cover in (
        ("PaperDollInfoFrame", "UI-Character-Tab-Highlight", (128, 32), "262829", box((128, 32), (6, 6, 6, 6), 6)),
        ("QuestFrame", "UI-QuestLogTitleHighlight", (128, 16), "4A4A4A", Image.new("L", (128, 16), 255)),
    ):
        path = LOGIN / folder / f"{name}.blp"
        path.parent.mkdir(parents=True, exist_ok=True)
        bubble.save(Image.alpha_composite(plain_box("000000", size), paint(size, (color, cover, 1))), path)


def banners():
    """The flags behind the races, as long cards, tinted a little in the color of each side."""
    for s, tail, wide, high, places in ((2, "2x", 1024, 2048, {"Alliance": 1, "Horde": 339}), (1, "", 512, 1024, {"Horde": 1, "Alliance": 171})):
        sheet = Image.new("RGBA", (wide, high), rgb(PANEL) + (0,))
        size = (168 * s, 794 * s)
        for side, left in places.items():
            fill, line = {"Alliance": ("17202B", "41648F"), "Horde": ("2A1819", "8F4141")}[side]
            inset = (6 * s, -20 * s, 6 * s, 32 * s)
            put(sheet, paint(size, (fill, box(size, inset, 14 * s), 1), (line, box(size, inset, 14 * s, s), 1)), left, 1)
        bubble.save(sheet, LOGIN / "Glues" / f"UICharacterCreateFactionFlags{tail}C60.blp")


# The screen for a new character: its own sheet, large and small, and the older one with what that lacks.
CREATE = """
gendericon-female 317 473 128 128
gendericon-female-selected 317 603 128 128
gendericon-male 317 733 128 128
gendericon-male-selected 317 863 128 128
icon-alliancebg 447 343 128 128
icon-body-frame 447 473 104 104
icon-body-mask 447 579 104 104
icon-body-selectedglow 475 183 146 146
icon-circle-frame 623 183 128 128
icon-circle-mask 753 183 128 128
icon-customize-accessories 519 1 156 158
icon-customize-accessories-selected 677 1 156 158
icon-customize-body 835 1 156 158
icon-customize-body-selected 1 183 156 158
icon-customize-hair 1 343 156 158
icon-customize-hair-selected 1 503 156 158
icon-customize-head 1 663 156 158
icon-customize-head-selected 1 823 156 158
icon-customize-mirror 159 183 156 158
icon-customize-mirror-selected 159 343 156 158
icon-customize-speechbubble 159 503 156 158
icon-customize-speechbubble-selected 159 663 156 158
icon-customize-torso 159 823 156 158
icon-customize-torso-selected 317 183 156 158
icon-frame 883 183 128 128
icon-frame-blue 707 343 128 128
icon-frame-blue-FX 183 1 166 166
icon-frame-red 837 343 128 128
icon-frame-red-FX 351 1 166 166
icon-hordebg 577 343 128 128
icon-mask 317 343 128 128
icon-selectedglow 1 1 180 180
"""
CREATE_SMALL = """
gendericon-female 161 306 64 64
gendericon-female-selected 161 372 64 64
gendericon-male 161 438 64 64
gendericon-male-selected 227 174 64 64
icon-alliancebg 293 174 64 64
icon-body-frame 449 93 52 52
icon-body-mask 227 306 52 52
icon-body-selectedglow 241 93 74 74
icon-circle-frame 317 93 64 64
icon-circle-mask 383 93 64 64
icon-customize-accessories 263 1 78 79
icon-customize-accessories-selected 343 1 78 79
icon-customize-body 423 1 78 79
icon-customize-body-selected 1 93 78 79
icon-customize-hair 1 174 78 79
icon-customize-hair-selected 1 255 78 79
icon-customize-head 1 336 78 79
icon-customize-head-selected 1 417 78 79
icon-customize-mirror 81 93 78 79
icon-customize-mirror-selected 81 174 78 79
icon-customize-speechbubble 81 255 78 79
icon-customize-speechbubble-selected 81 336 78 79
icon-customize-torso 81 417 78 79
icon-customize-torso-selected 161 93 78 79
icon-frame 161 174 64 64
icon-frame-blue 425 174 64 64
icon-frame-blue-FX 93 1 83 83
icon-frame-red 227 240 64 64
icon-frame-red-FX 178 1 83 83
icon-hordebg 359 174 64 64
icon-mask 161 240 64 64
icon-selectedglow 1 1 90 90
"""
CREATE_OLD = """
banner-bottom 1 1975 200 64
banner-middle 1149 259 200 194
banner-top 1345 497 200 49
customize-backbutton 1723 419 76 76
customize-backbutton-disabled 1801 419 76 76
customize-backbutton-down 1881 419 76 76
customize-button-redglow 281 1777 106 102
customize-dropdown-icon-lock 389 1777 30 43
customize-dropdown-linemouseover-middle 2043 1 1 40
customize-dropdown-linemouseover-side 2029 1 12 40
customize-dropdown-newtagglow 1149 455 40 40
customize-dropdownbox 439 497 300 76
customize-dropdownbox-hover 741 497 300 76
customize-dropdownbox-open 1043 497 300 76
customize-nextbutton 1959 419 76 76
customize-nextbutton-disabled 281 1881 76 76
customize-nextbutton-down 359 1881 76 76
customize-palette 1923 213 84 20
customize-palette-glow 1923 235 84 20
customize-palette-half 519 471 84 20
customize-palette-selected 1819 213 102 40
customize-playbutton 281 1959 76 76
customize-playbutton-down 359 1959 76 76
customize-speakeroffbutton 1547 497 76 76
customize-speakeroffbutton-down 1625 497 76 76
customize-speakeronbutton 1703 497 76 76
customize-speakeronbutton-down 1781 497 76 76
customize-stopbutton 1937 497 76 76
customize-stopbutton-down 1859 497 76 76
gendericon-female 281 1 256 256
gendericon-female-selected 539 1 256 256
gendericon-male 797 1 256 256
gendericon-male-selected 1055 1 256 256
icon-alliance 1351 259 184 200
icon-customize-accessories 1723 259 156 158
icon-customize-accessories-selected 1881 259 156 158
icon-customize-body 281 497 156 158
icon-customize-body-selected 281 657 156 158
icon-customize-hair 1819 1 208 210
icon-customize-hair-selected 519 259 208 210
icon-customize-head 281 817 156 158
icon-customize-head-selected 281 977 156 158
icon-customize-mirror 281 1137 156 158
icon-customize-mirror-selected 281 1297 156 158
icon-customize-speechbubble 281 1457 156 158
icon-customize-speechbubble-selected 281 1617 156 158
icon-customize-torso 729 259 208 210
icon-customize-torso-selected 939 259 208 210
icon-dice 1313 1 256 256
icon-horde 1537 259 184 200
icon-requiredarrow 439 575 80 66
ring-alliance 1 1 278 280
ring-alliance-disabled 1 283 278 280
ring-customizebackground 1571 1 246 246
ring-horde 1 565 278 280
ring-horde-disabled 1 847 278 280
ring-metaldark 1 1129 278 280
ring-metaldark-disabled 1 1411 278 280
ring-metallight 1 1693 278 280
ring-racialtrait 1191 455 38 38
ring-select 281 259 236 236
tooltip-background 92 2041 1 1
tooltip-corner 203 1975 68 68
tooltip-side 273 1975 1 68
tooltip-top 276 1975 1 68
vignette-bottom 439 643 1 577
vignette-sides 521 575 703 1
vignette-sides-widescreen 1 2041 89 1
vignette-top 439 1222 1 451
"""
SIDES = {"alliance": ("17202B", "41648F"), "horde": ("2A1819", "8F4141")}


def figure(size, center, across, draw):
    """A sign in a square of 100. draw(d, p) gets p for points, p(x, y, ...) in pixels."""
    def scaled(d, f):
        left, top, k = center[0] - across / 2, center[1] - across / 2, across / 100
        d.scale = k * f
        draw(d, lambda *v: tuple(((top if i % 2 else left) + n * k) * f for i, n in enumerate(v)))
    return mask(size, scaled)


def person(d, p):
    d.ellipse(p(40, 2, 60, 22), fill=255)
    for box_ in ((33, 26, 67, 60), (35, 48, 48, 98), (52, 48, 65, 98), (21, 27, 31, 64), (69, 27, 79, 64)):
        d.rounded_rectangle(p(*box_), 5 * d.scale, fill=255)


def face(d, p):
    d.ellipse(p(29, 6, 71, 58), fill=255)
    d.rounded_rectangle(p(41, 48, 59, 76), 3 * d.scale, fill=255)
    d.chord(p(10, 68, 90, 128), 180, 360, fill=255)


def comb(d, p):
    d.rounded_rectangle(p(6, 24, 94, 46), 6 * d.scale, fill=255)
    for x in range(6, 95, 11):
        d.rounded_rectangle(p(x, 38, x + 5.5, 78), 2 * d.scale, fill=255)


def necklace(d, p):
    d.arc(p(16, -26, 84, 62), 0, 180, fill=255, width=round(7 * d.scale))
    d.polygon(p(50, 58, 64, 76, 50, 96, 36, 76), fill=255)


def mirror(d, p):
    d.ellipse(p(23, 0, 77, 58), fill=255)
    d.ellipse(p(31, 8, 69, 50), fill=0)
    d.line(p(41, 33, 56, 17), fill=255, width=round(5 * d.scale))
    d.rounded_rectangle(p(44, 55, 56, 98), 5 * d.scale, fill=255)


def speech(d, p):
    d.rounded_rectangle(p(5, 12, 95, 70), 14 * d.scale, fill=255)
    d.polygon(p(20, 64, 20, 92, 48, 66), fill=255)
    for x in (28, 50, 72):
        d.ellipse(p(x - 6, 35, x + 6, 47), fill=0)


def curve(points, steps=12):
    """A closed line that runs smoothly through all points."""
    n, line = len(points), []
    for i in range(n):
        a, b, c, d = (points[(i + k) % n] for k in (-1, 0, 1, 2))
        for t in (k / steps for k in range(steps)):
            line += [(2 * q + (r - o) * t + (2 * o - 5 * q + 4 * r - u) * t ** 2 + (3 * q - o - 3 * r + u) * t ** 3) / 2 for o, q, r, u in zip(a, b, c, d)]
    return line


def both(half):
    """Points of the right side, from the top down, and the same on the left."""
    return half + [(100 - x, y) for x, y in reversed(half)]


def man(d, p):
    ears = [(68, 33), (71.5, 34), (71, 42), (67, 46)]
    jaw = [(65, 54), (58, 63), (50, 66), (42, 63), (35, 54)]
    hair = [(32, 26), (31, 19), (36, 14), (43, 12), (50, 8), (60, 8), (68, 14), (69, 25)]
    d.polygon(p(*curve(hair + ears + jaw + [(100 - x, y) for x, y in reversed(ears)])), fill=255)
    d.polygon(p(*curve(both([(58, 58), (59, 70), (70, 76), (86, 82), (94, 93), (96, 115)]))), fill=255)


def woman(d, p):
    d.polygon(p(*curve(both([(56, 8), (66, 15), (71, 30), (73, 48), (71, 60), (64, 63.5), (55, 62)]))), fill=255)
    d.polygon(p(*curve(both([(55, 56), (56, 69), (66, 75), (80, 81), (88, 92), (90, 115)]))), fill=255)


def dice(d, p):
    d.rounded_rectangle(p(5, 5, 95, 95), 18 * d.scale, fill=255)
    for x, y in ((29, 29), (71, 29), (50, 50), (29, 71), (71, 71)):
        d.ellipse(p(x - 8, y - 8, x + 8, y + 8), fill=0)


FIGURES = {"accessories": necklace, "body": person, "hair": comb, "head": face, "mirror": mirror, "speechbubble": speech}


def ring(size, inset, line=0):
    inset = (inset,) * 4 if isinstance(inset, (int, float)) else inset
    return box(size, inset, size[0], line)


def shade(size, steps):
    """Black that gets lighter along the longer side: (share of the way, how dark)."""
    w, h = size
    def dark(at):
        for (a, one), (b, two) in zip(steps, steps[1:]):
            if at <= b:
                return round((one + (two - one) * (at - a) / (b - a)) * 255)
        return 0
    image = Image.new("RGBA", size, (0, 0, 0, 0))
    image.putdata([(0, 0, 0, dark((x if w > h else y) / (max(w, h) - 1))) for y in range(h) for x in range(w)])
    return image


def glow(cover, soft):
    return cover.filter(ImageFilter.GaussianBlur(soft))


def small_button(name, size):
    """A square button of the older sheet, with its sign."""
    down, off = name.endswith("-down"), name.endswith("disabled")
    inset, mark = (13, 14, 12, 14), FAINT if off else "FFFFFF" if down else TEXT
    if name.startswith("back"):
        cover = stroke(size, ((43, 27), (32, 38), (43, 49)), 5)
    elif name.startswith("next"):
        cover = stroke(size, ((34, 27), (45, 38), (34, 49)), 5)
    elif name.startswith("play"):
        cover = mask(size, lambda d, f: d.polygon([(x * f, y * f) for x, y in ((31, 26), (51, 38), (31, 50))], fill=255))
    elif name.startswith("stop"):
        cover = rounded(size, 28, 3)
    else:
        cover = sign(SOUND, size, 30)
        if name.startswith("speakeroff"):
            cover = ImageChops.lighter(ImageChops.subtract(cover, stroke(size, ((28, 23), (54, 49)), 4)), stroke(size, ((25, 26), (51, 52)), 3))
    return paint(size, (PRESSED if down else OFF if off else BUTTON, box(size, inset, 10), 1), (LINE, box(size, inset, 10, 2), 0.5 if off else 1), (mark, cover, 1))


def create_piece(name, size):
    w, h = size
    side = "horde" if "horde" in name or "red" in name else "alliance"
    chosen = name.endswith("selected")
    if name.startswith("icon-customize"):
        what = name.removeprefix("icon-customize-").removesuffix("-selected")
        inset, center, across = w * 0.187, (w / 2, h / 2), w * 0.33
        cover = sign(CLOTHES, size, round(w * 0.4)) if what == "torso" else figure(size, center, across, FIGURES[what])
        line = w * (0.026 if chosen else 0.013)
        return paint(size, (PRESSED if chosen else BUTTON, ring(size, inset), 1), (TEXT if chosen else LINE, ring(size, inset, line), 1), ("FFFFFF" if chosen else "A9AFB3", cover, 1))
    if name.startswith("gendericon"):
        cover = figure(size, (w / 2, h / 2), w, woman if "female" in name else man)
        return Image.alpha_composite(plain_box(PRESSED if chosen else BUTTON, size), paint(size, ("FFFFFF" if chosen else "A9AFB3", cover, 1)))
    if name in ("icon-alliancebg", "icon-hordebg"):
        return Image.alpha_composite(plain_box(SIDES[side][0], size), emblem(side.capitalize(), size, round(h * 0.76)))
    if name in ("icon-alliance", "icon-horde"):
        return emblem(side.capitalize(), size, 108)
    if name.startswith(("icon-frame", "icon-body-frame")):
        color = SIDES[side][1] if "blue" in name or "red" in name else LINE
        return paint(size, (color, rounded(size, w * 0.01, w * 0.14, w * 0.05), 1))
    if name in ("icon-mask", "icon-body-mask"):
        return paint(size, ("FFFFFF", rounded(size, 0, w * 0.11), 1))
    if name.endswith("selectedglow"):
        line = rounded(size, w * 0.128, w * 0.12, w * 0.035)
        return paint(size, (TEXT, glow(rounded(size, w * 0.12, w * 0.12, w * 0.04), w * 0.02), 0.5), (TEXT, line, 1))
    if name == "icon-circle-frame":
        return paint(size, (LINE, ring(size, [v * w / 128 for v in (3, 2, 3, 4)], w * 0.055), 1))
    if name == "icon-circle-mask":
        return paint(size, ("FFFFFF", ring(size, [v * w / 128 for v in (6, 5, 6, 7)]), 1))

    # From here on only in the older sheet.
    if name == "icon-dice":
        return paint(size, (TEXT, figure(size, (127, 129), 190, dice), 1))
    if name == "icon-requiredarrow":
        point = mask(size, lambda d, f: d.polygon([(x * f, y * f) for x, y in ((26, 25), (54, 25), (40, 40))], fill=255))
        return paint(size, ("C62F35", glow(box(size, (18, 16, 18, 16), 16), 5), 1), ("FFFFFF", point, 1))
    if name.startswith("ring"):
        if name == "ring-customizebackground":
            return paint(size, (BUTTON, ring(size, 60), 1))
        if name == "ring-racialtrait":
            return paint(size, (LINE, ring(size, 0, 1.5), 1))
        if name == "ring-select":
            return paint(size, (TEXT, glow(ring(size, 32, 12), 6), 0.4), (TEXT, ring(size, 33, 10), 1))
        color = {"ring-metaldark": LINE, "ring-metallight": "8E959A"}.get(name.removesuffix("-disabled"), SIDES[side][1])
        off = name.endswith("disabled")
        return paint(size, (color, ring(size, (54, 56, 56, 56) if "metal" in name else 62, 8), 0.5 if off else 1))
    if name.startswith("vignette"):
        return shade(size, {
            "vignette-bottom": ((0, 0), (0.5, 0), (0.7, 0.34), (0.85, 0.7), (1, 0.95)),
            "vignette-sides": ((0, 0.82), (0.2, 0.78), (0.43, 0.45), (0.72, 0.03), (0.76, 0), (1, 0)),
            "vignette-sides-widescreen": ((0, 0.6), (0.5, 0.25), (1, 0)),
            "vignette-top": ((0, 0.69), (0.11, 0.4), (0.22, 0.05), (0.27, 0), (1, 0)),
        }[name])
    if name.startswith("banner"):
        inset = {"top": (8, 7, 8, -30), "middle": (8, -30, 8, -30), "bottom": (8, -30, 8, 9)}[name[7:]]
        return paint(size, (PRESSED, box(size, inset, 20), 1), (LINE, box(size, inset, 20, 2), 1))
    if name.startswith("tooltip"):
        if name == "tooltip-background":
            return plain_box(PANEL, size)
        inset = (31, 31, -20, -20) if name == "tooltip-corner" else (-20, 31, -20, -20)
        return paint(size, (PANEL, box(size, inset, 10), 1), (LINE, box(size, inset, 10, 2), 1))
    what = name.removeprefix("customize-")
    if "button" in what and "glow" not in what:
        return small_button(what, size)
    if what.startswith("dropdownbox"):
        layers = [(BUTTON if what == "dropdownbox" else PRESSED, box(size, (14,) * 4, 8), 1), (LINE, box(size, (14,) * 4, 8, 2), 1)]
        if what.endswith("hover"):
            layers.append((TEXT, mask(size, lambda d, f: d.polygon([(x * f, y * f) for x, y in ((140, 62), (160, 62), (150, 70))], fill=255)), 1))
        return paint(size, *layers)
    if what == "button-redglow":
        return paint(size, ("E46962", glow(box(size, (24,) * 4, 12, 4), 4), 1))
    if what == "dropdown-icon-lock":
        return paint(size, (FAINT, sign(LOCK, size, 38), 1))
    if what == "dropdown-newtagglow":
        return paint(size, (TEXT, glow(ring(size, 15), 3), 1))
    if what.startswith("dropdown-linemouseover"):
        return plain_box("FFFFFF", size) if w == 1 else paint(size, ("FFFFFF", box(size, (0, 0, -20, 0), 8), 1))
    # The colors to choose from: whole, the left half for two of them, and the line around the chosen one.
    if what == "palette-selected":
        return paint(size, (TEXT, box(size, (2, 6, 11, 5), 12, 2), 1))
    cover = box(size, (0, 2, 42, 1) if what == "palette-half" else (0, 2, 7, 1), 6)
    return paint(size, ("FFFFFF", cover, 0.2 if what == "palette-glow" else 1))


def creation():
    glues = LOGIN / "Glues"
    (glues / "CharacterCreate").mkdir(parents=True, exist_ok=True)
    for text, size, name in ((CREATE, 1024, "UICharacterCreateGlues2xC60"), (CREATE_SMALL, 512, "UICharacterCreateGluesC60"), (CREATE_OLD, 2048, "CharacterCreate/CharacterCreate")):
        sheet = Image.new("RGBA", (size, size), rgb(BUTTON) + (0,))
        for piece, left, top, w, h in table(text):
            put(sheet, create_piece(piece, (w, h)), left, top)
        bubble.save(fewer(sheet), glues / f"{name}.blp")


if __name__ == "__main__":
    tooltip()
    fields()
    dialog()
    buttons()
    more_buttons()
    characters()
    folds()
    signs()
    panels()
    boxes()
    scrollbars()
    dropdowns()
    forms()
    tabs()
    realms()
    banners()
    creation()
