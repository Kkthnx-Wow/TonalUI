"""Makes the quest icons in Media/Quests: python Tools/make-quests.py <folder with active.png, ready.png and so on>

The pictures are the drawings in Tools/quest-icons, saved large by a browser with a clear background. They are
white, because the addon gives them the colors of the theme.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent
OUT = ROOT.parent / "Media" / "Quests"


def main(folder):
    OUT.mkdir(parents=True, exist_ok=True)
    for drawing in sorted((ROOT / "quest-icons").glob("*.svg")):
        name = drawing.stem
        alpha = Image.open(folder / f"{name}.png").convert("RGBA").getchannel("A")
        for size in (16, 32, 64):
            image = Image.new("RGBA", (size, size), (255, 255, 255, 0))
            image.putalpha(alpha.resize((size, size), Image.LANCZOS))
            image.save(OUT / f"{name}-{size}.tga", format="TGA", compression=None)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
