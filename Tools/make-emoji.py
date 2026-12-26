"""Makes the emoji pictures in Media/Emoji: python Tools/make-emoji.py <folder>

The folder holds Noto Color Emoji pictures as the noto-emoji repository has them in 2D/png/72,
named like emoji_u1f600.png. The list of emoji is read from Messages/Emoji.lua, so a new one
is added there first. Each becomes a 64 pixel TGA, a power of two as the game wants.
One that is made already and not in the folder stays as it is.
"""
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Media" / "Emoji"
SIZE = 64


def codes():
    text = (ROOT / "Messages" / "Emoji.lua").read_text(encoding="utf-8")
    return re.findall(r'\{ "([0-9a-f]+)",', text)


def main(folder):
    OUT.mkdir(exist_ok=True)
    wanted = codes()
    for code in wanted:
        source = Path(folder) / f"emoji_u{code}.png"
        if not source.exists() and (OUT / f"{code}.tga").exists():
            continue
        picture = Image.open(source).convert("RGBA")
        # Scaled with the colour weighed by its opacity, so the edges do not turn dark.
        small = picture.convert("RGBa").resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
        small.save(OUT / f"{code}.tga", format="TGA", compression=None)
    for old in OUT.glob("*.tga"):
        if old.stem not in wanted:
            old.unlink()
    print(f"{len(wanted)} emoji in {OUT}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
