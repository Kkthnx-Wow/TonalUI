"""Makes the class icons in Media/Classes: python Tools/make-classes.py <folder with the pictures> [style]

With a style, such as "white", the files are named CLASS-STYLE-SIZE.tga and the icons the cards
show stay as they are.

The folder holds one picture for each class, PNG or WebP with a clear background and the name of
the class in the file name, such as "ClassIcon_druid.webp". With several for one class the largest
is taken. Empty edges are cut off, so all icons end up equally large.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Media" / "Classes"
CLASSES = ("warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid")
SIZES = (32, 64, 128)


def find(folder, name):
    files = [f for f in folder.iterdir() if f.suffix.lower() in (".png", ".webp") and name in f.stem.lower()]
    if not files:
        raise SystemExit(f"no picture for {name} in {folder}")
    return max((Image.open(f).convert("RGBA") for f in files), key=lambda image: image.width * image.height)


def square(image, name):
    if image.getchannel("A").getextrema()[0] > 250:
        raise SystemExit(f"the picture for {name} has no clear background")
    cut = image.crop(image.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox())
    side = max(cut.size)
    result = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    result.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return result


def main(folder, style=None):
    OUT.mkdir(parents=True, exist_ok=True)
    tag = f"-{style.upper()}" if style else ""
    for name in CLASSES:
        image = square(find(folder, name), name)
        for size in SIZES:
            # Premultiplied, so that clear pixels leave no dark edge.
            small = image.convert("RGBa").resize((size, size), Image.LANCZOS).convert("RGBA")
            small.save(OUT / f"{name.upper()}{tag}-{size}.tga", format="TGA", compression=None)


main(Path(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else None)
