"""Makes the faction emblems in Media/Factions: python Tools/make-factions.py

The pictures lie in Tools/faction-icons with a clear background, Alliance on the left half and Horde
on the right. small.png is plain, for up to 64 pixels. large.png has rivets, scratches and embers,
which only show from there on. The small ones are made lighter, or the dark metal would hardly show
on our dark cards.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCES = {"small": (16, 32, 64), "large": (128, 256)}
# Each color times this, which keeps it as strong as it was.
LIGHTER = {"small": 1.25, "large": 1}


def square(image):
    # The faint end of the embers does not count, or it would make the emblem smaller.
    cut = image.crop(image.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())
    side = max(cut.size)
    result = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    result.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return result


def main():
    for source, sizes in SOURCES.items():
        sheet = Image.open(ROOT / "Tools" / "faction-icons" / f"{source}.png").convert("RGBA")
        half = sheet.width // 2
        for index, name in enumerate(("Alliance", "Horde")):
            image = square(sheet.crop((index * half, 0, (index + 1) * half, sheet.height)))
            alpha = image.getchannel("A")
            curve = [min(255, round(v * LIGHTER[source])) for v in range(256)]
            image = image.convert("RGB").point(curve * 3)
            image.putalpha(alpha)
            for size in sizes:
                # Premultiplied, so that clear pixels leave no dark edge.
                small = image.convert("RGBa").resize((size, size), Image.LANCZOS).convert("RGBA")
                small.save(ROOT / "Media" / "Factions" / f"{name}-{size}.tga", format="TGA", compression=None)


if __name__ == "__main__":
    main()
