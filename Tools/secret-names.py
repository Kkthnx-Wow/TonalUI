"""Writes tests/secret_names.lua: the functions of the game whose answer can be secret.

Read from Blizzard's own documents, so run it again after a patch:

    python Tools/secret-names.py ["<folder Blizzard_APIDocumentationGenerated>"]

tests/test_secrets.lua looks for places in our source that use such an answer unasked.
"""

import re
import sys
from pathlib import Path

ADDON = Path(__file__).resolve().parent.parent
DOCS = max(ADDON.parents[2].glob("BlizzardInterfaceCode-*")) / "Interface/AddOns/Blizzard_APIDocumentationGenerated"

FUNCTION = re.compile(r'\n\t\t\{\n\t\t\tName = "(\w+)",\n\t\t\tType = "Function",(.*?)\n\t\t\},', re.S)
MARK = re.compile(r"\b(Secret\w+|ConditionalSecret\w*|ChecksForbiddenAspects)\s*=")
# These are about what a function takes, not about what it answers.
TAKES = {"SecretArguments", "SecretArgumentsAddAspect", "SecretValue"}
# Which kind counts when a name has several: the first one here.
ORDER = ["secret", "focus", "anchor", "widget"]
ANSWER = re.compile(r'\{ Name = "\w+", Type = "(\w+)"(.*)')
TEXTS = {"cstring", "string", "stringView", "WOWGUID", "textureAtlas"}


def letters(answers):
    """One letter for each answer: n for never secret, b for yes or no, t for a text, o for the rest."""
    return "".join(
        "n" if "NeverSecret = true" in rest else "b" if kind == "bool" else "t" if kind in TEXTS else "o"
        for kind, rest in ANSWER.findall(answers)
    )


def merge(old, new):
    """The strictest letter of two functions with one name: b, o, t, n."""
    size = max(len(old), len(new))
    return "".join(min(pair, key="botn-".index) for pair in zip(old.ljust(size, "-"), new.ljust(size, "-")))


def kind_of(mark):
    if mark == "SecretReturnsForAspect":
        return "widget"
    if mark == "SecretWhenAnchoringSecret":
        return "anchor"
    if mark == "ChecksForbiddenAspects":
        return "focus"
    return "secret"


def main():
    docs = Path(sys.argv[1]) if len(sys.argv) > 1 else DOCS
    found, types = {}, {}
    for path in sorted(docs.glob("*.lua")):
        for name, body in FUNCTION.findall(path.read_text(encoding="utf-8")):
            # The arguments have marks of their own.
            head, _, answers = body.partition("\n\t\t\tReturns =\n")
            marks = set(MARK.findall(head.partition("\n\t\t\tArguments =\n")[0])) | set(MARK.findall(answers))
            kinds = {kind_of(mark) for mark in marks - TAKES}
            if answers and kinds:
                found.setdefault(name, set()).update(kinds)
                types[name] = merge(types.get(name, ""), letters(answers))
    if "HasFocus" not in found:
        sys.exit("HasFocus is missing: the documents look different now")
    lines = [
        "-- Made by Tools/secret-names.py from Blizzard's documents. Do not edit.",
        "-- secret: hidden in fights, dungeons or for some units. focus: hidden when the game forbids to ask.",
        "-- anchor and widget: hidden once something hidden was given to the widget.",
        "-- Then a letter for each answer: n never secret, b yes or no, t a text, o anything else.",
        "return {",
    ]
    for name in sorted(found):
        kind = min(found[name], key=ORDER.index)
        lines.append(f'\t{name} = "{kind} {types[name]}",')
    lines.append("}")
    out = ADDON / "tests" / "secret_names.lua"
    out.write_bytes(("\n".join(lines) + "\n").encode("utf-8"))
    print(f"{out.name}: {len(found)} names")


if __name__ == "__main__":
    main()
