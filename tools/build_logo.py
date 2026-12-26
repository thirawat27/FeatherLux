"""Draws the logos: a feather that catches the last light of the day, in the colours of the palette.

The feather stands alone, with nothing behind it:

  docs/assets/icon.svg     in few blocks, for browser tabs and next to the name on the website
  docs/assets/shader.png   in more blocks, for the download section, the README and the Java pack
  bedrock/pack_icon.png    the same picture, shown in the game's pack list

Run:  python tools/build_logo.py      (needs numpy and pillow)
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "docs/assets"
P = {k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], float)
     for k, v in json.loads((ROOT / "palette/palette.json").read_text(encoding="utf-8")).items()}


# From quill to tip: the side that faces the light, and the side in the shade.
LIGHT = [P["SKY_CORAL"], P["BLOCK_AMBER"], P["SUN_DAWN"], P["SUN_NOON"]]
SHADE = [P["SKY_VIOLET"], np.array([200, 112, 127.]), P["SUN_DUSK"], P["BLOCK_AMBER"]]


def feather(size, quill, length, width, bend, cuts, shaft):
    """RGBA blocks of a feather that points to the top right; `cuts` are the gaps in its vane."""
    y, x = np.mgrid[0:size, 0:size]
    along = (x - quill[0] + quill[1] - y) / np.sqrt(2) / length
    across = (x - quill[0] - quill[1] + y) / np.sqrt(2) - bend * np.sin(np.clip(along, 0, 1) * np.pi)
    t = np.clip((along - .22) / .78, 0, 1)
    half = width * np.sin(np.pi * t ** .72) ** .75
    vane = (abs(across) <= half) & (along > .22) & (along <= 1)
    for side, place in cuts:
        vane &= ~((np.sign(across) == side) & (abs(along * length - abs(across) * .9 - place) < .55) & (abs(across) > half * .45))
    art = np.zeros((size, size, 4))
    tone = np.clip(along * 4.2 - .6, 0, 3.99).astype(int)
    colours = np.where((across < 0)[..., None], np.array(LIGHT)[tone], np.array(SHADE)[tone])
    art[vane] = np.dstack([colours, np.full((size, size), 255)])[vane]
    stem = (abs(across) < shaft) & (along > 0) & (along < .9)
    art[stem] = [*P["SUN_NOON"], 255]
    art[stem & (along <= .22)] = [*P["MIST_DAWN"], 255]
    return art


SMALL = dict(size=16, quill=(1, 14.4), length=18.5, width=4.6, bend=-.6, cuts=[(1, 8), (-1, 11)], shaft=.6)
LARGE = dict(size=32, quill=(3, 29), length=37, width=8.6, bend=-2.2, cuts=[(1, 12.5), (1, 19), (-1, 16), (-1, 24)], shaft=.72)


def centred(art):
    ys, xs = np.nonzero(art[..., 3])
    size = len(art)
    move = [(size - np.ptp(v) - 1) // 2 - v.min() for v in (ys, xs)]
    return np.roll(art, move, (0, 1)).round().astype(np.uint8)


def write_svg(path, art):
    """One path per colour; blocks in a row are joined."""
    rows = {}
    for y, row in enumerate(art.tolist()):
        x = 0
        while x < len(row):
            start, colour = x, row[x]
            while x < len(row) and row[x] == colour:
                x += 1
            if colour[3]:
                rows.setdefault("#%02X%02X%02X" % tuple(colour[:3]), []).append(f"M{start} {y}h{x - start}v1h-{x - start}z")
    paths = "".join(f'<path fill="{colour}" d="{"".join(parts)}"/>' for colour, parts in rows.items())
    path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {len(art)} {len(art)}" shape-rendering="crispEdges">{paths}</svg>\n',
                    encoding="utf-8", newline="\n")


def main():
    write_svg(ASSETS / "icon.svg", centred(feather(**SMALL)))
    fine = Image.fromarray(centred(feather(**LARGE)))
    fine.resize((768, 768), Image.NEAREST).save(ASSETS / "shader.png", optimize=True)
    fine.resize((256, 256), Image.NEAREST).save(ROOT / "bedrock/pack_icon.png", optimize=True)


if __name__ == "__main__":
    main()
