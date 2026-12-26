"""Makes the class icons in Media/Classes: python Tools/make-classes.py Tools/class-icons/classes.png

The picture has a clear background and all nine icons in three rows, by the English name of the
class: druid, hunter, mage, then paladin, priest, rogue, then shaman, warlock, warrior. Empty edges
are cut off, so all icons end up equally large, one clear pixel from the edge.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Media" / "Classes"
CLASSES = ("druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior")
SIZES = (32, 64, 128)


def square(image, name):
    alpha = image.getchannel("A")
    if alpha.getextrema()[0] > 250:
        raise SystemExit(f"the picture for {name} has no clear background")
    box = alpha.point(lambda v: 255 if v > 16 else 0).getbbox()
    if not box:
        raise SystemExit(f"no picture for {name}")
    cut = image.crop(box)
    side = max(cut.size)
    result = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    result.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return result


def main(file):
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(file).convert("RGBA")
    for index, name in enumerate(CLASSES):
        row, column = divmod(index, 3)
        part = sheet.crop((column * sheet.width // 3, row * sheet.height // 3,
                           (column + 1) * sheet.width // 3, (row + 1) * sheet.height // 3))
        image = square(part, name)
        for size in SIZES:
            # Premultiplied, so that clear pixels leave no dark edge.
            small = image.convert("RGBa").resize((size - 2, size - 2), Image.LANCZOS).convert("RGBA")
            # The clear pixel keeps the tips smooth, and nothing is drawn beyond them when an icon is
            # shown with room around it (Windows/Spells.lua).
            result = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            result.paste(small, (1, 1))
            result.save(OUT / f"{name.upper()}-{size}.tga", format="TGA", compression=None)


main(Path(sys.argv[1]))
