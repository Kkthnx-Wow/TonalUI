"""Packs the addon for players: python Tools/make-package.py [--test NAME]

Writes dist/TonalUI-VERSION.zip with the files the .toc loads, the media and the licenses, and
nothing else. --test adds NAME to the version and keeps the files in Dev, which help to find out
what is wrong; without it they are left out. Stops when a file is missing.
"""
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KEEP = ("LICENSE.txt", "Bindings.xml")


def main(test=None):
    toc = (ROOT / "TonalUI.toc").read_text(encoding="utf-8")
    if not test:
        toc = "".join(line for line in toc.splitlines(True) if not line.startswith("Dev\\"))
    version = re.search(r"^## Version: (\S+)", toc, re.M)[1]
    if test:
        version = f"{version}-{test}"
        toc = re.sub(r"^(## Version: ).*", rf"\g<1>{version}", toc, flags=re.M)
    listed = [line.strip().replace("\\", "/") for line in toc.splitlines() if line.strip() and not line.startswith("#")]
    media = [p.relative_to(ROOT).as_posix() for p in (ROOT / "Media").rglob("*") if p.is_file()]
    notes = [p.relative_to(ROOT).as_posix() for p in (ROOT / "Libraries").rglob("*") if p.is_file() and p.suffix != ".lua"]
    files = sorted(set(listed + media + notes + list(KEEP)))
    missing = [f for f in files if not (ROOT / f).is_file()]
    if missing:
        raise SystemExit("missing: " + ", ".join(missing))
    out = ROOT / "dist" / f"TonalUI-{version}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as pack:
        pack.writestr("TonalUI/TonalUI.toc", toc)
        for name in files:
            pack.write(ROOT / name, "TonalUI/" + name)
    print(out, len(files) + 1, "files", out.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--test" else None)
