"""Makes the role icons in Media/Roles: python Tools/make-roles.py <folder with tank.png, healer.png and so on>

The pictures are the drawings in Tools/role-icons, saved large by a browser with a clear background.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Media" / "Roles"
NAMES = {"tank": "TANK", "healer": "HEALER", "damage": "DAMAGER", "ranged": "RANGED", "newcomer": "NEWCOMER"}


def main(folder):
    OUT.mkdir(parents=True, exist_ok=True)
    for file, name in NAMES.items():
        image = Image.open(folder / f"{file}.png").convert("RGBa")
        for size in (16, 32, 64, 128):
            image.resize((size, size), Image.LANCZOS).convert("RGBA").save(OUT / f"{name}-{size}.tga", format="TGA", compression=None)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
