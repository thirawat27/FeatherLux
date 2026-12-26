"""Paints the block textures of the Bedrock pack: colour, MERS (metal, glow, roughness, light passing
through) and height. Everything is drawn here from numbers; no picture of the game is read.

Texture sets may only point at pictures in their own pack, so each block needs its own colour picture too.

Run:  python tools/build_textures.py [SHEET.png]      (needs numpy and pillow)
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BLOCKS = ROOT / "bedrock/textures/blocks"
N = 16
Y, X = np.mgrid[0:N, 0:N]
made = {}


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)], float)


def random(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def noise(rng, across, down=None):
    """Seamless soft noise with the given number of cells each way, stretched to 0-1."""
    down = down or across
    grid = rng.random((down, across))
    x, y = (X + .5) / N * across, (Y + .5) / N * down
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = grid[j % down, i % across] * (1 - fx) + grid[j % down, (i + 1) % across] * fx
    low = grid[(j + 1) % down, i % across] * (1 - fx) + grid[(j + 1) % down, (i + 1) % across] * fx
    out = top * (1 - fy) + low * fy
    return (out - out.min()) / (np.ptp(out) or 1)


def cells(rng, count, squash=1.0):
    """Seamless pebbles: number of the nearest centre, and 0 at the seams to 1 in the middle."""
    centres = []
    while len(centres) < count:  # keep centres apart, so no pebble is a sliver
        p = rng.random(2) * N
        gap = [np.hypot(*(np.abs(p - q) - N * (np.abs(p - q) > N / 2))) for q in centres]
        if not gap or min(gap) > N * .72 / np.sqrt(count) * rng.random() ** .2:
            centres.append(p)
    distance = []
    for cx, cy in centres:
        dx, dy = np.abs(X + .5 - cx), np.abs(Y + .5 - cy)
        distance.append(np.hypot(np.minimum(dx, N - dx) * squash, np.minimum(dy, N - dy)))
    order = np.sort(distance, 0)
    return np.argmin(distance, 0), np.clip((order[1] - order[0]) / 3.2, 0, 1)


def ramp(base, tones=7, depth=.42, light=.30):
    """Tones of one colour: shadows lean to blue-green, lights to warm white."""
    base, out = rgb(base) if isinstance(base, str) else base, []
    for t in np.linspace(-1, 1, tones):
        out.append(base + (np.array([22, 44, 58]) - base) * -t * depth if t < 0 else base + (np.array([255, 246, 226]) - base) * t * light)
    return np.array(out)


def shade(height, colours):
    return colours[np.clip((height * len(colours)).astype(int), 0, len(colours) - 1)]


def save(name, colour, metal=0, glow=0, rough=200, through=0, height=None, alpha=255):
    """Writes one block. Values may be single numbers or 16x16 maps; animations are stacked downwards."""
    colour = np.asarray(colour, float)
    shape = colour.shape[:2]
    def flat(v):
        return np.broadcast_to(np.asarray(v, float), shape)
    def picture(*layers):
        return np.dstack([flat(v) for v in layers]).clip(0, 255).round().astype(np.uint8)
    path = BLOCKS / name
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(picture(*np.moveaxis(colour, 2, 0), alpha), "RGBA").save(f"{path}.png")
    Image.fromarray(picture(metal, glow, rough, through), "RGBA").save(f"{path}_mers.png")
    short = path.name
    layers = {"color": short, "metalness_emissive_roughness_subsurface": f"{short}_mers"}
    if height is not None:
        Image.fromarray(picture(np.asarray(height) * 255)[:, :, 0], "L").save(f"{path}_height.png")
        layers["heightmap"] = f"{short}_height"
    Path(f"{path}.texture_set.json").write_text(json.dumps({"format_version": "1.21.30", "minecraft:texture_set": layers}, indent=2) + "\n",
                                                encoding="utf-8", newline="\n")
    made[name] = picture(*np.moveaxis(colour, 2, 0), alpha)[:N], picture(glow)[:N, :, 0]


# ---- stone -------------------------------------------------------------------------------------

STONE, DEEP = "#83878C", "#4A4C56"


def rock(name, layered=False):
    """Height of plain rock: short flat patches. Every row and column is evened out, so walls show no stripes."""
    rng = random(name)
    h = .6 * noise(rng, 4 if layered else 5, 16 if layered else 8) + .25 * noise(rng, 8, 16) + .15 * rng.random((N, N))
    for _ in range(3):
        h = h - .85 * (h.mean(0, keepdims=True) - h.mean()) - .85 * (h.mean(1, keepdims=True) - h.mean())
    h = (h - h.min()) / np.ptp(h)
    return .24 + .50 * h


def pebbles(name, count, squash=1.0):
    rng = random(name)
    number, middle = cells(rng, count, squash)
    lift = rng.random(count)[number] * .22
    lit = (np.roll(number, 1, 0) != number) * .14 - (np.roll(number, -1, 0) != number) * .12
    return np.clip(.14 + .52 * middle ** .6 + lift + lit + .07 * rng.random((N, N)), 0, .99)


def bricks(name, rows, across, seam=.10):
    """Rows of bricks with a lit top edge, a shaded bottom edge and dark seams."""
    rng = random(name)
    tall, wide = N // rows, N // across
    row = Y // tall
    x = (X + (row % 2) * wide // 2) % N
    y = Y % tall
    tone = rng.random((rows, across))[row, x // wide] * .16
    h = .42 + tone + .12 * noise(rng, 8) + .05 * rng.random((N, N))
    h = np.where(y == 0, h + .16, h)
    h = np.where(y == tall - 2, h - .10, h)
    return np.where((y == tall - 1) | (x % wide == wide - 1), seam, h).clip(0, .99)


def slab(name, border=True):
    """A polished face with a thin bevel."""
    h = .48 + .16 * (noise(random(name), 4) - .5) + .04 * random(name + "x").random((N, N))
    if border:
        h = np.where((Y == 0) | (X == 0), .78, h)
        h = np.where((Y == N - 1) | (X == N - 1), .16, h)
    return h


def moss(name, colour, h, share):
    rng = random(name + "moss")
    where = noise(rng, 5) * .5 + noise(rng, 8) * .35 + rng.random((N, N)) * .15
    where = where > np.quantile(where, 1 - share)
    green = shade((h * .7 + .3 * rng.random((N, N))).clip(0, .99), ramp("#66804A"))
    return np.where(where[..., None], green, colour), where


def stones():
    def put(name, h, base, rough=205, **more):
        save(name, shade(h, ramp(base)), rough=rough - 40 * (h - .5), height=.5 + (h - .5) * .5, **more)
    put("stone", rock("stone"), STONE)
    put("cobblestone", pebbles("cobblestone", 11), "#85888B", 215)
    put("stonebrick", bricks("stonebrick", 2, 1), STONE, 185)
    put("stone_slab_top", slab("stone_slab_top"), "#9EA2A5", 140)
    put("stone_slab_side", np.where(Y % 8 == 0, .8, np.where(Y % 8 == 7, .14, slab("slab_side", False))), "#9EA2A5", 140)
    carved = slab("stonebrick_carved")
    ring = np.maximum(abs(X - 7.5), abs(Y - 7.5))
    carved = np.where((ring > 5) & (ring < 6), .14, np.where((ring > 2) & (ring < 3), .18, np.where((ring > 3) & (ring < 4), .74, carved)))
    put("stonebrick_carved", carved, STONE, 180)
    h = bricks("stonebrick", 2, 1)
    walk, x = random("cracks"), 4
    for y in range(N):
        h[y, x % N] = h[(y + 3) % N, (x + 9) % N] = .08
        x += walk.integers(-1, 2)
    put("stonebrick_cracked", h, STONE, 200)
    for name, h, base in (("cobblestone_mossy", pebbles("cobblestone", 11), "#85888B"), ("stonebrick_mossy", bricks("stonebrick", 2, 1), STONE)):
        colour, where = moss(name, shade(h, ramp(base)), h, .42)
        save(name, colour, rough=np.where(where, 235, 200), through=np.where(where, 70, 0), height=.5 + (h - .5) * .5)
    for name, base, spots in (("granite", "#A0705C", "#D9B9A6"), ("diorite", "#C3C5C6", "#83878C"), ("andesite", "#888C8C", "#B9BEBC")):
        rng = random(name)
        grain = noise(rng, 8) * .6 + rng.random((N, N)) * .4
        for suffix, h, rough in (("", rock(name), 200), ("_smooth", slab(name), 95)):
            colour = shade(h, ramp(base, light=.22))
            colour = np.where((grain > .72)[..., None], colour * .45 + rgb(spots) * .55, colour)
            save(f"stone_{name}{suffix}", colour, rough=rough, height=.5 + (h - .5) * .4)
    put("deepslate/deepslate", rock("deepslate", True), DEEP, 195)
    put("deepslate/deepslate_top", pebbles("deepslate_top", 7) * .5 + .24, DEEP, 195)
    put("deepslate/cobbled_deepslate", pebbles("cobbled_deepslate", 12, .6), "#50525C", 210)
    put("deepslate/polished_deepslate", slab("polished_deepslate"), "#4C4E58", 110)
    put("deepslate/deepslate_bricks", bricks("deepslate_bricks", 4, 2), "#484A54", 165)
    tiles = slab("tiles", False)
    tiles = np.where((X % 8 == 0) | (Y % 8 == 0), .74, np.where((X % 8 == 7) | (Y % 8 == 7), .1, tiles + .12 * ((X // 8 + Y // 8) % 2)))
    put("deepslate/deepslate_tiles", tiles, "#3B3D47", 140)
    glassy = pebbles("obsidian", 6) * .7 + .1
    save("obsidian", shade(glassy, ramp("#241D38", depth=.5, light=.32)), rough=45, height=.5 + (glassy - .5) * .25)
    tears = noise(random("tears"), 6, 5) > .80
    colour = np.where(tears[..., None], shade(noise(random("tears"), 6, 5) * .99, ramp("#9A5CF0", light=.5)), shade(glassy, ramp("#241D38", light=.32)))
    save("crying_obsidian", colour, glow=np.where(tears, 170, 0), rough=45, height=.5 + (glassy - .5) * .25)


# ---- metal and mineral blocks -------------------------------------------------------------------

def plate(name, lines=0):
    """A brushed metal plate with a bevel; `lines` cuts it into tiles."""
    rng = random(name)
    h = .50 + .22 * (noise(rng, 2, 16) - .5) + .10 * (noise(rng, 4) - .5) + .10 * (X - Y) / -N
    size = N // max(lines, 1)
    x, y = X % size, Y % size
    h = np.where((x == 0) | (y == 0), .88, h)
    return np.where((x == size - 1) | (y == size - 1), .12, h).clip(0, .99)


def minerals():
    for name, base, rough in (("iron_block", "#D3D6D8", 70), ("gold_block", "#F6C846", 50), ("netherite_block", "#4D484C", 95)):
        h = plate(name)
        if name == "netherite_block":
            ring = np.maximum(abs(X - 7.5), abs(Y - 7.5))
            h = np.where((ring > 4) & (ring < 5), .2, np.where((ring > 3) & (ring < 4), .7, h))
        else:
            h = np.where((Y % 5 == 4) & (X > 1) & (X < 14), h - .14, h)
        save(name, shade(h, ramp(base, depth=.38, light=.55)), metal=255, rough=rough + 40 * (1 - h), height=.5 + (h - .5) * .45)
    for age, (prefix, base, rust) in enumerate((("", "#C9714F", 0), ("exposed_", "#A98270", .22), ("weathered_", "#6C9A75", .72), ("oxidized_", "#55A88A", 1))):
        for name, h in ((f"{prefix}copper" if prefix else "copper_block", plate("copper")), (f"{prefix}cut_copper", plate("cut", 2))):
            spots = noise(random("rust" + prefix), 6 if age < 3 else 4)
            green = spots > 1 - rust * .55 if age in (1, 2) else np.full((N, N), age == 3)
            other = "#6FB095" if age == 1 else "#A07A62"
            mask = green if age == 1 else (~green if age == 2 else np.zeros((N, N), bool))
            colour = np.where(mask[..., None], shade(h, ramp(other)), shade(h, ramp(base, light=.42)))
            bare = {0: 1, 1: ~mask, 2: mask, 3: 0}[age]
            save(name, colour, metal=np.asarray(bare) * 255, rough=np.where(np.broadcast_to(bare, (N, N)), 75, 175), height=.5 + (h - .5) * .45)
    for name, base in (("raw_iron_block", "#B69478"), ("raw_gold_block", "#DDA53A"), ("raw_copper_block", "#A96A4C")):
        h = pebbles(name, 10)
        save(name, shade(h, ramp(base, light=.4)), metal=np.where(h > .5, 255, 0), rough=130 + 60 * (1 - h), height=.5 + (h - .5) * .5)
    for name, base, glow in (("diamond_block", "#5CDCD6", 0), ("emerald_block", "#2FC765", 0), ("lapis_block", "#2B55B4", 0),
                             ("redstone_block", "#C32418", 90), ("coal_block", "#2A2C31", 0), ("amethyst_block", "#8D68C8", 0)):
        rng = random(name)
        if name in ("diamond_block", "emerald_block"):  # cut stones: four facets that meet in the middle
            x, y = X % 8 - 3.5, Y % 8 - 3.5
            h = np.where(abs(x) > abs(y), np.where(x < 0, .62, .34), np.where(y < 0, .84, .22)) + .08 * rng.random((N, N))
            h = np.where(np.maximum(abs(x), abs(y)) < 2, .60 + .3 * (x + y < 0), h)
        elif name == "amethyst_block":
            h = pebbles(name, 9, 1.5)
        else:
            h = plate(name) * .55 + pebbles(name, 9) * .4
        rough = {"coal_block": 150, "lapis_block": 90, "redstone_block": 110}.get(name, 28)
        save(name, shade(h, ramp(base, light=.55)), rough=rough, glow=glow * h, through=60 if rough == 28 else 0, height=.5 + (h - .5) * .4)
    for name, h in (("quartz_block_top", slab("quartz")), ("quartz_block_side", slab("quartz")), ("quartz_block_bottom", slab("quartz", False)),
                    ("quartz_bricks", bricks("quartz_bricks", 4, 2, .3)), ("quartz_block_lines", .55 + .25 * np.cos(X * np.pi / 2) - .3 * (X % 4 == 3)),
                    ("quartz_block_lines_top", slab("quartz")), ("quartz_block_chiseled_top", slab("quartz"))):
        save(name, shade(h.clip(0, .99), ramp("#E9E2D8", depth=.24, light=.6)), rough=60, through=30, height=.5 + (h - .5) * .3)
    h = slab("chiseled")
    ring = np.hypot(X - 7.5, Y - 7.5)
    h = np.where((ring > 4.4) & (ring < 5.6), .2, np.where(ring < 2, .3, h))
    save("quartz_block_chiseled", shade(h, ramp("#E9E2D8", depth=.24, light=.6)), rough=60, through=30, height=.5 + (h - .5) * .3)


# Rows of pixels, one letter per tone (a darkest to d lightest).
CRYSTAL = (".dc.", "dcbb", "cbba", ".ba."), ("dc.", "cba", ".a."), (".d.", "dcb", "cba", ".a.")
NUGGET = ("dcc.", "cbbb", ".aba"), (".dc", "cbb", "ba."), ("dcb", "bba")
DUST = ("d.c", ".cb", "ba."), (".d.", "cbc", ".a."), ("dc", "ab")
COAL = ("cbb.", "bbab", ".abb"), (".cb", "bba", "ab."), ("bc", "ab")
SPOTS = (1, 1), (10, 1), (6, 6), (1, 11), (11, 10), (12, 6)


def ores():
    kinds = {  # shapes, colour, metal, glow, roughness
        "coal": (COAL, "#2B2D33", 0, 0, 120), "iron": (NUGGET, "#D8A888", 255, 24, 90), "copper": (NUGGET, "#D9764C", 255, 24, 90),
        "gold": (NUGGET, "#FBCB3F", 255, 60, 60), "redstone": (DUST, "#F0301E", 0, 190, 90), "lapis": (DUST, "#2C62D6", 0, 90, 80),
        "emerald": (CRYSTAL, "#1FD468", 0, 120, 25), "diamond": (CRYSTAL, "#54E4E0", 0, 120, 20)}
    grounds = {"": (rock("stone"), STONE), "deepslate/deepslate_": (rock("deepslate", True), DEEP)}
    nether = noise(random("netherrack"), 8) * .5 + random("netherrack").random((N, N)) * .3 + .1, "#74302C"
    jobs = [(f"{prefix}{kind}_ore", ground, look) for prefix, ground in grounds.items() for kind, look in kinds.items()]
    jobs += [("nether_gold_ore", nether, kinds["gold"]), ("quartz_ore", nether, (CRYSTAL, "#EFE6DC", 0, 14, 50))]
    for name, (ground, base), (shapes, tint, metal, glow, rough) in jobs:
        h, tones = ground.copy(), ramp(tint, 4, .5, .6)
        colour = shade(h, ramp(base))
        gem = np.zeros((N, N))
        for i, (x, y) in enumerate(SPOTS):
            for dy, row in enumerate(shapes[i % len(shapes)]):
                for dx, letter in enumerate(row):
                    if letter != ".":
                        colour[(y + dy) % N, (x + dx) % N] = tones["abcd".index(letter)]
                        gem[(y + dy) % N, (x + dx) % N] = .55 + .15 * "abcd".index(letter)
        edge = (gem == 0) & ((np.roll(gem, 1, 0) > 0) | (np.roll(gem, 1, 1) > 0))
        colour[edge] *= .72  # a small shadow seats the ore in the rock
        save(name, colour, metal=np.where(gem > 0, metal, 0), glow=glow * gem, rough=np.where(gem > 0, rough, 200),
             height=np.where(gem > 0, .55 + gem * .3, .5 + (h - .5) * .4 - .08 * edge))


# ---- wood and leaves ----------------------------------------------------------------------------

WOODS = {  # game name: planks, bark, planks file, log files, stripped files
    "oak": ("#B08B55", "#6C553A", "planks_oak", "log_oak{}", "stripped_oak_log{}"),
    "spruce": ("#7C5A36", "#453120", "planks_spruce", "log_spruce{}", "stripped_spruce_log{}"),
    "birch": ("#CDB980", "#D6D5CC", "planks_birch", "log_birch{}", "stripped_birch_log{}"),
    "jungle": ("#AC7C57", "#5B4A26", "planks_jungle", "log_jungle{}", "stripped_jungle_log{}"),
    "acacia": ("#B2603A", "#6B665D", "planks_acacia", "log_acacia{}", "stripped_acacia_log{}"),
    "dark_oak": ("#4E3620", "#3A2C1A", "planks_big_oak", "log_big_oak{}", "stripped_dark_oak_log{}"),
    "mangrove": ("#7F3A34", "#56442C", "mangrove_planks", "mangrove_log{}", "stripped_mangrove_log{}"),
    "cherry": ("#E6B8B0", "#4A2E3A", "cherry_planks", "cherry_log{}", "stripped_cherry_log{}"),
    "pale_oak": ("#E6DCD6", "#5C5350", "pale_oak_planks", "pale_oak_log{}", "stripped_pale_oak_log{}"),
}


def boards(name):
    """Four boards with long grain, a dark gap and one joint each."""
    rng = random("boards")
    row, y = Y // 4, Y % 4
    grain = noise(rng, 2, 16) * .5 + noise(rng, 4, 16) * .3 + random(name).random((N, N)) * .12
    h = .30 + grain * .5 + rng.random(4)[row] * .10
    h = np.where(y == 0, h + .10, h)
    joint = np.array([11, 4, 14, 7])[row]
    h = np.where(X == joint, .20, np.where(X == (joint + 1) % N, h + .12, h))
    return np.where(y == 3, .06, h).clip(0, .99)


def woods():
    def put(name, h, base, rough=190):
        save(name, shade(h, ramp(base, depth=.40, light=.26)), rough=rough - 30 * h, height=.5 + (h - .5) * .5)
    for wood, (plank, bark, planks, log, stripped) in WOODS.items():
        put(planks, boards(wood), plank, 165)
        split = wood in ("mangrove", "cherry", "pale_oak")
        side, top = ("_side", "_top") if split else ("", "_top")
        rng = random(wood + "bark")
        h = noise(rng, 8, 3) * .5 + noise(rng, 16, 5) * .38 + .12 * rng.random((N, N))
        h = h - .6 * (h.mean(1, keepdims=True) - h.mean())
        h = ((h - h.min()) / np.ptp(h)).clip(0, .99)
        if wood == "birch":  # pale paper bark with short dark dashes
            colour = shade(.45 + .4 * h, ramp(bark, depth=.25))
            for x, y, long in ((1, 2, 4), (9, 4, 3), (4, 7, 5), (12, 9, 3), (0, 12, 3), (7, 13, 5)):
                colour[y, [(x + i) % N for i in range(long)]] = rgb("#3B3A36")
                h[y, [(x + i) % N for i in range(long)]] = .1
            save(log.format(side), colour, rough=170, height=.5 + (h - .5) * .3)
        else:
            put(log.format(side), h, bark, 225)
        ring = np.maximum(abs(X - 7.5), abs(Y - 7.5)) * .75 + np.hypot(X - 7.5, Y - 7.5) * .25
        rings = (.52 + .24 * np.cos(ring * np.pi * .9) + .08 * random(wood).random((N, N))).clip(0, .99)
        edge = np.maximum(abs(X - 7.5), abs(Y - 7.5)) > 7
        colour = np.where(edge[..., None], shade(.2 + .5 * h, ramp(bark)), shade(rings, ramp(plank, depth=.36)))
        save(log.format(top), colour, rough=185, height=np.where(edge, .62, .5 + (rings - .5) * .3))
        fine = (.3 + .4 * noise(random(wood + "s"), 16, 3) + .15 * noise(random(wood + "t"), 16, 8)).clip(0, .99)
        put(stripped.format(side), fine, plank, 150)
        save(stripped.format(top), shade(np.where(edge, .22, rings), ramp(plank, depth=.36)), rough=165, height=np.where(edge, .58, .5 + (rings - .5) * .3))


def foliage(name):
    """Tufts of small leaves: height, and where light falls through."""
    rng = random(name)
    h = np.full((N, N), -1.0)
    for i in range(46):
        x, y, tone = rng.integers(N), rng.integers(N), .25 + .6 * i / 46
        for dx, dy, lift in ((0, 0, .12), (1, 0, .02), (0, 1, 0), (1, 1, -.12)) if i % 3 else ((0, 0, .14), (1, 0, .02), (-1, 1, -.02), (0, 1, -.1)):
            h[(y + dy) % N, (x + dx) % N] = tone + lift
    return h.clip(-1, .99), h < 0


def leaves():
    tinted = {"leaves_oak": "#79A84B", "leaves_spruce": "#619961", "leaves_birch": "#80A755", "leaves_jungle": "#59AE30",
              "leaves_acacia": "#AEA42A", "leaves_big_oak": "#59AE30", "mangrove_leaves": "#8DB127"}
    own = {"cherry_leaves": "#EDB3CC", "azalea_leaves": "#6C8F35", "pale_oak_leaves": "#8B9588"}
    for name in [*tinted, *own]:
        h, holes = foliage(name)
        full = np.where(holes, .04, h)
        # The game multiplies these with the colour of the biome, so they are painted in grey.
        tones = ramp("#A4A4A4", depth=0, light=0) * np.linspace(.42, 1.32, 7)[:, None] if name in tinted else ramp(own[name], depth=.5, light=.42)
        glow = dict(rough=190, through=150)
        save(name, shade(full, tones), alpha=np.where(holes, 0, 255), **glow)
        save(f"{name}_opaque", shade(full, tones), **glow)
        if name in tinted:
            save(f"{name}_carried", shade(full, tones) * rgb(tinted[name]) / 255, alpha=np.where(holes, 0, 255), **glow)
    h, holes = foliage("azalea_leaves")
    colour = shade(np.where(holes, .04, h), ramp(own["azalea_leaves"], depth=.5, light=.42))
    for x, y in ((2, 3), (9, 1), (13, 7), (5, 9), (10, 12), (1, 13)):
        for dx, dy, tone in ((0, 0, "#F6D7EE"), (1, 0, "#D98BD0"), (0, 1, "#D98BD0"), (1, 1, "#A958A6")):
            colour[(y + dy) % N, (x + dx) % N] = rgb(tone)
            holes[(y + dy) % N, (x + dx) % N] = False
    save("azalea_leaves_flowers", colour, rough=190, through=150, alpha=np.where(holes, 0, 255))
    save("azalea_leaves_flowers_opaque", colour, rough=190, through=150)


# ---- glass and lights ---------------------------------------------------------------------------

DYES = {"white": "#F1F4F2", "orange": "#EE8130", "magenta": "#C257B8", "light_blue": "#6DB6E0", "yellow": "#F5CE4A", "lime": "#86C440",
        "pink": "#EFA3BC", "gray": "#4F555A", "silver": "#A3A8A6", "cyan": "#26929A", "purple": "#8445B5", "blue": "#3D4CAE",
        "brown": "#7D5334", "green": "#5F7F2C", "red": "#B33A32", "black": "#22242A"}


def glass():
    frame = (X == 0) | (Y == 0) | (X == N - 1) | (Y == N - 1)
    glint = ((X + Y == 7) & (X > 1) & (X < 6)) | ((X + Y == 9) & (X > 2) & (X < 5)) | ((X + Y == 23) & (X > 9) & (X < 14))
    clear = np.where(((X == N - 1) | (Y == N - 1))[..., None], rgb("#A9CBD2"), rgb("#E4F6F6"))
    save("glass", clear, rough=8, alpha=np.where(frame | glint, 255, 0))
    save("glass_pane_top", np.where((abs(X - 7.5) < 1)[..., None], rgb("#E4F6F6"), rgb("#BCD9DE")), rough=8)
    for dye, tint in DYES.items():
        tones = ramp(tint, light=.45)
        colour = np.where(glint[..., None], tones[6], np.where(frame[..., None], tones[4], tones[3]))
        save(f"glass_{dye}", colour, rough=8, alpha=np.where(frame, 205, np.where(glint, 170, 112)))
        save(f"glass_pane_top_{dye}", np.where((abs(X - 7.5) < 1)[..., None], tones[5], tones[3]), rough=8, alpha=205)
    dark = ramp("#3B3246", light=.35)
    save("tinted_glass", np.where(frame[..., None], dark[4], dark[2]), rough=8, alpha=np.where(frame, 235, 190))


def lights():
    number, middle = cells(random("glowstone"), 9)
    h = (.12 + .62 * middle + .22 * random("glowstone").random(9)[number]).clip(0, .99)
    save("glowstone", shade(h, np.array([rgb(c) for c in ("#7C4A22", "#A9672B", "#D08A3A", "#EDAE55", "#FBCB7C", "#FFE3A8", "#FFF5D8")])),
         glow=60 + 170 * h, rough=130, height=.5 + (h - .5) * .4)
    h = (.95 - np.hypot(X - 7.5, Y - 7.5) / 13 + .22 * (noise(random("shroomlight"), 8) - .5)).clip(0, .99)
    save("shroomlight", shade(h, ramp("#EC8A3E", light=.72)), glow=50 + 160 * h, rough=170, through=80, height=.5 + (h - .5) * .2)
    frame = (X % 15 == 0) | (Y % 15 == 0)
    cross = (abs(X - 7.5) < 1) | (abs(Y - 7.5) < 1)
    bulb = (.9 - np.hypot(X % 8 - 3.5, Y % 8 - 3.5) / 7).clip(0, .99)
    for state, tint, glow in (("on", "#F2A24C", 200), ("off", "#6B4327", 0)):
        colour = np.where((frame | cross)[..., None], rgb("#5C3A2C") * (.8 + .3 * (Y < 8))[..., None], shade(bulb, ramp(tint, light=.75 if glow else .2)))
        save(f"redstone_lamp_{state}", colour, glow=np.where(frame | cross, 0, glow * bulb), rough=np.where(frame | cross, 150, 60),
             height=np.where(frame | cross, .62, .46))
    for name, tint in (("ochre", "#F3D98E"), ("verdant", "#BFE3B4"), ("pearlescent", "#E8CBE2")):
        side = (.45 + .4 * noise(random(name), 4, 2) + .1 * (Y < 2) - .2 * (Y > 13)).clip(0, .99)
        top = (.98 - np.maximum(abs(X - 7.5), abs(Y - 7.5)) / 13 + .1 * noise(random(name), 8)).clip(0, .99)
        for face, h in (("side", side), ("top", top)):
            save(f"{name}_froglight_{face}", shade(h, ramp(tint, depth=.24, light=.7)), glow=90 + 110 * h, rough=120, through=90, height=.5 + (h - .5) * .2)
    # Animated blocks: the game steps through the frames stacked below each other.
    colours, glows = [], []
    for step in range(5):
        wave = .5 + .5 * np.sin((np.hypot(X - 7.5, Y - 7.5) / 3.2 - step / 5) * 2 * np.pi)
        tiles = np.where((X % 8 == 7) | (Y % 8 == 7) | frame, .22, .55 + .3 * wave).clip(0, .99)
        colours.append(shade(tiles, ramp("#B5DAD2", depth=.36, light=.85)))
        glows.append(70 + 130 * tiles)
    save("sea_lantern", np.vstack(colours), glow=np.vstack(glows), rough=50, through=60)
    crust = pebbles("magma", 9)
    colours, glows = [], []
    for step in range(3):
        heat = (1 - crust * 1.45 + .12 * np.sin(step * 2 * np.pi / 3 + 9 * noise(random("heat"), 4))).clip(0, 1)
        colours.append(np.where((heat > .3)[..., None], shade(heat.clip(0, .99), np.array([rgb(c) for c in ("#5A1E12", "#8F2D12", "#C94A14", "#F07A1E", "#FFB040")])),
                                shade(crust, ramp("#4A2A24"))))
        glows.append(np.where(heat > .3, 230 * heat, 0))
    save("magma", np.vstack(colours), glow=np.vstack(glows), rough=200)


def icon():
    """The pack picture: a low sun over still water, in the colours of the pack."""
    palette = {k: rgb(v) for k, v in json.loads((ROOT / "palette/palette.json").read_text(encoding="utf-8")).items()}
    y, x = np.mgrid[0:32, 0:32]
    bands = [palette[k] for k in ("SKY_ZENITH_DAY", "SKY_VIOLET", "SKY_CORAL", "SUN_DAWN")]
    place = np.clip(y / 21 * 3, 0, 2.99)
    low = place.astype(int)
    art = np.array(bands)[low] * (1 - (place - low))[..., None] + np.array(bands)[low + 1] * (place - low)[..., None]
    sun = np.maximum(abs(x - 15.5), abs(y - 14.5)) + np.minimum(abs(x - 15.5), abs(y - 14.5)) * .45 < 7
    art[sun] = palette["BLOCK_AMBER"] * .45 + 255 * .55
    hills = y > 19 - 3 * np.sin(x / 5.2) - 1.5 * np.sin(x / 2.1 + 1)
    art[hills & (y < 22)] = palette["NIGHT_AMBIENT"]
    sea = y >= 22
    art[sea] = (palette["WATER_SHORE"] * (1 - (y - 22) / 10)[..., None] + palette["WATER_DEEP"] * ((y - 22) / 10)[..., None])[sea]
    art[sea & (abs(x - 15.5) < 6 - (y - 22) * .3) & (y % 3 != 2)] = palette["SUN_DAWN"]
    Image.fromarray(art.clip(0, 255).astype(np.uint8)).resize((256, 256), Image.NEAREST).save(ROOT / "bedrock/pack_icon.png")


def main():
    for old in BLOCKS.rglob("*.*"):
        old.unlink()
    for paint in (stones, minerals, ores, woods, leaves, glass, lights, icon):
        paint()
    print(len(made), "texture sets")
    if len(sys.argv) > 1:  # every block as a 3x3 wall, with its glow
        tile, across = 48 * 2 + 8, 18
        sheet = Image.new("RGB", (across * tile, -(-len(made) // across) * tile), (60, 84, 96))
        for i, (colour, _) in enumerate(made.values()):
            wall = Image.fromarray(np.tile(colour, (3, 3, 1)), "RGBA").resize((96, 96), Image.NEAREST)
            sheet.paste(wall, (i % across * tile + 4, i // across * tile + 4), wall)
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
