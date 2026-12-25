"""Makes the faction icons in Media/Factions: python Tools/make-factions.py <folder with alliance.png and horde.png>

The pictures are the drawings in Tools/faction-icons, saved large by a browser with a clear background.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Media" / "Factions"


def main(folder):
    OUT.mkdir(parents=True, exist_ok=True)
    for name in ("Alliance", "Horde"):
        image = Image.open(folder / f"{name.lower()}.png").convert("RGBa")
        for size in (16, 32, 64):
            image.resize((size, size), Image.LANCZOS).convert("RGBA").save(OUT / f"{name}-{size}.tga", format="TGA", compression=None)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
