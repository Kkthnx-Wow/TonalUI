"""Puts our class icons on the screen for a new character: python Tools/make-class-icons.py

The game keeps them in one picture with the portraits of all races, which are Blizzard's. So that picture is
made on the player's own computer, from the game that is installed there, and must never be published: git ignores
it. The game's files are only read. Writes into Extras/Login/Interface, from where Install pictures.bat copies it.
"""
import importlib.util
import io
import struct
import zlib
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("skins", HERE / "make-skins.py")
skins = importlib.util.module_from_spec(spec)
spec.loader.exec_module(skins)

FLAVOR = HERE.parents[3]
GAME = FLAVOR.parent
OUT = skins.LOGIN / "Glues" / "CharacterCreate" / "CharacterCreateIcons.blp"
# interface/glues/charactercreate/charactercreateicons, and where its class icons are.
SHEET, SIZE, CELL = 1662186, (2048, 1024), 128
PLACES = {
    "DRUID": (1, 261), "HUNTER": (1, 521), "MAGE": (1, 651), "PALADIN": (131, 1), "PRIEST": (131, 131),
    "ROGUE": (131, 261), "SHAMAN": (131, 391), "WARLOCK": (131, 521), "WARRIOR": (131, 651),
}


def build():
    """The settings of the installed build."""
    product = (FLAVOR / ".flavor.info").read_text().split()[-1]
    head, *rows = (line.split("|") for line in (GAME / ".build.info").read_text(encoding="utf-8").splitlines())
    names = [name.split("!")[0] for name in head]
    key = next(row["Build Key"] for row in (dict(zip(names, r)) for r in rows) if row["Product"] == product)
    lines = (GAME / "Data" / "config" / key[:2] / key[2:4] / key).read_text().splitlines()
    return {name: value.split() for name, value in (line.split(" = ", 1) for line in lines if " = " in line)}


def index():
    """Where each stored file is: the start of its key -> archive, offset, size."""
    newest, places = {}, {}
    for path in sorted((GAME / "Data" / "data").glob("*.idx")):
        newest[path.name[:2]] = path
    for path in newest.values():
        data = path.read_bytes()
        at = (8 + struct.unpack_from("<I", data)[0] + 15) & ~15
        end = at + 8 + struct.unpack_from("<I", data, at)[0]
        for i in range(at + 8, end - 17, 18):
            low, size = struct.unpack_from(">I", data, i + 10)[0], struct.unpack_from("<I", data, i + 14)[0]
            places.setdefault(data[i:i + 9], (data[i + 9] << 2 | low >> 30, low & 0x3FFFFFFF, size))
    return places


def unpack(data):
    """The content of a stored file, which is in blocks that may be packed."""
    if data[:4] != b"BLTE":
        raise SystemExit("The game's data has a form this tool does not know.")
    def block(part, size=0):
        # A block of another kind is locked. Nothing here needs one.
        return part[1:] if part[:1] == b"N" else zlib.decompress(part[1:]) if part[:1] == b"Z" else bytes(size)
    at = struct.unpack_from(">I", data, 4)[0]
    if not at:
        return block(data[8:])
    parts = []
    for i in range(int.from_bytes(data[9:12], "big")):
        packed, size = struct.unpack_from(">II", data, 12 + 24 * i)
        parts.append(block(data[at:at + packed], size))
        at += packed
    return b"".join(parts)


class Storage:
    def __init__(self):
        self.places, settings = index(), build()
        table = self.read(bytes.fromhex(settings["encoding"][1]))
        page = struct.unpack_from(">H", table, 5)[0] * 1024
        pages, names = struct.unpack_from(">I", table, 9)[0], struct.unpack_from(">I", table, 18)[0]
        self.keys = {}
        for i in range(pages):
            at = 22 + names + pages * 32 + i * page
            end = at + page
            while at < end and table[at]:
                self.keys[table[at + 6:at + 22]] = table[at + 22:at + 38]
                at += 22 + 16 * table[at]
        self.root = self.read(self.keys[bytes.fromhex(settings["root"][0])])

    def read(self, key):
        archive, offset, size = self.places[key[:9]]
        with open(GAME / "Data" / "data" / f"data.{archive:03d}", "rb") as file:
            file.seek(offset)
            return unpack(file.read(size)[30:])

    def file(self, number):
        root = self.root
        at, version = struct.unpack_from("<II", root, 4)
        while at < len(root):
            if version >= 2:
                count, _, a, b, c = struct.unpack_from("<IIIIB", root, at)
                flags, at = a | b | c << 17, at + 17
            else:
                count, flags, _ = struct.unpack_from("<III", root, at)
                at += 12
            keys, now = at + 4 * count, -1
            for i, step in enumerate(struct.unpack_from(f"<{count}i", root, at)):
                now += step + 1
                if now == number:
                    key = self.keys.get(root[keys + 16 * i:keys + 16 * i + 16])
                    if key and key[:9] in self.places:
                        return self.read(key)
            at = keys + 16 * count + (0 if flags & 0x10000000 else 8 * count)
        raise SystemExit("The picture is not on this computer.")


def picture(data):
    size = struct.unpack_from("<2I", data, 12)
    if data[8] == 3:
        start = struct.unpack_from("<I", data, 20)[0]
        return Image.frombytes("RGBA", size, data[start:start + 4 * size[0] * size[1]], "raw", "BGRA")
    return Image.open(io.BytesIO(data)).convert("RGBA")


def main():
    sheet = picture(Storage().file(SHEET))
    if sheet.size != SIZE:
        raise SystemExit("The game's picture has changed, so the places are no longer right.")
    for name, (left, top) in PLACES.items():
        icon = Image.open(skins.MEDIA / "Classes" / f"{name}-128.tga").convert("RGBA").resize((104, 104), Image.LANCZOS)
        ground = skins.plain_box(skins.BUTTON, (CELL, CELL))
        ground.alpha_composite(icon, (12, 12))
        skins.put(sheet, ground, left, top)
    # All colors, as 256 would spoil the portraits.
    head = b"BLP2" + struct.pack("<I4B2I", 1, 3, 8, 8, 0, *SIZE)
    body = sheet.tobytes("raw", "BGRA")
    head += struct.pack("<16I", 1172, *[0] * 15) + struct.pack("<16I", len(body), *[0] * 15) + bytes(1024)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(head + body)
    print("Made for this computer only, do not publish:", OUT)


if __name__ == "__main__":
    main()
