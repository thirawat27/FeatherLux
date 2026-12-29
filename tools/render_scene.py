"""Draws a small block scene with the pack's real programs. This is a simulator, NOT Minecraft:
it only shows whether light, shadows, colours and fog behave as intended.

First run tools/check_java.py, then:
    python tools/render_scene.py CHECK_OUTPUT/shaders GAME_JAR OUTPUT_FOLDER [scene ...]

Needs: numpy, pillow, moderngl. Vanilla textures are read from your own game jar; only rendered pictures are saved.
"""
import io
import math
import re
import sys
import zipfile
from pathlib import Path

import moderngl
import numpy as np
from PIL import Image

import resolve
import test_worlds
from test_worlds import SIZE

WIDTH, HEIGHT = 1280, 720
FAR = 128.0

# name: (folder prefix, sun angle 0..1, options)
SCENES = {
    "dawn": ("", 0.035, {"yaw": 62}),
    "morning": ("", 0.09, {}),
    "noon": ("", 0.215, {}),
    "sunset": ("", 0.466, {"yaw": -68}),
    "dusk": ("", 0.478, {"yaw": -30}),
    "night": ("", 0.720, {"up": -14, "cold": 1.0}),
    "rain": ("", 0.200, {"rain": 1.0}),
    "torches": ("", 0.720, {"close": True}),
    "lake": ("", 0.10, {"lake": True}),
    "underwater": ("", 0.18, {"diving": True}),
    # A portal, stained glass and ice in front of a lake: none may let the water shine through its own colour.
    "panes": ("", 0.10, {"lake": True, "world": "panes"}),
    "panes-night": ("", 0.70, {"lake": True, "world": "panes"}),
    "moonlake": ("", 0.567, {"moon": True, "yaw": 78, "up": -3}),
    "blockclouds": ("", 0.567, {"moon": True, "yaw": 78, "up": -3}),
    "ores": ("", 0.2, {"mine": True}),
    "nether": ("world-1_", 0.75, {"world": "crimson", "eye": (44.0, 15.5, 74.0), "yaw": 0, "up": 4, "lift": 26.0}),
    "crimson": ("world-1_", 0.75, {"world": "crimson", "eye": (25.0, 15.0, 72.0), "yaw": 24, "up": -6, "lift": 26.0, "biome": "flCrimson"}),
    "warped": ("world-1_", 0.75, {"world": "warped", "eye": (44.0, 21.0, 80.0), "yaw": 0, "up": 12, "lift": 26.0, "biome": "flWarped"}),
    "soul": ("world-1_", 0.75, {"world": "crimson", "eye": (44.0, 15.5, 74.0), "yaw": 0, "up": 4, "lift": 26.0, "biome": "flSoul"}),
    "ash": ("world-1_", 0.75, {"world": "crimson", "eye": (44.0, 15.5, 74.0), "yaw": 0, "up": 4, "lift": 26.0, "biome": "flAsh"}),
    "end": ("world1_", 0.25, {"world": "end", "tilt": -69, "eye": (50.0, 14.5, 4.0), "yaw": 176, "up": -12, "lift": 50.0}),
    "snow": ("", 0.700, {"world": "snow", "eye": (44.0, 13.5, 68.0), "yaw": 8, "up": -7, "cold": 1.0}),
    "cherry": ("", 0.075, {"world": "cherry", "eye": (49.0, 12.0, 82.0), "yaw": 6, "up": 4}),
    "canyon": ("", 0.445, {"world": "canyon", "eye": (42.0, 15.5, 62.0), "yaw": 38, "up": -3}),
    "village": ("", 0.535, {"world": "village", "eye": (46.5, 11.6, 80.0), "yaw": 0, "up": 0}),
    "village-rain": ("", 0.480, {"world": "village", "eye": (44.0, 11.0, 58.0), "yaw": 12, "up": 6, "rain": 1.0}),
    # The clock is set to a moment at which the pack's own strike hangs in front of the camera.
    "storm": ("", 0.620, {"world": "coast", "eye": (56.0, 15.0, 84.0), "yaw": -42, "up": -7, "rain": 1.0, "strike": 0.05}),
    "downpour": ("", 0.300, {"world": "forest", "eye": (31.0, 11.6, 46.6), "yaw": 88, "up": -7, "rain": 1.0}),
    "thunder": ("", 0.300, {"world": "forest", "eye": (31.0, 11.6, 46.6), "yaw": 88, "up": -7, "rain": 1.0, "thunder": True}),
    "sun": ("", 0.085, {"yaw": 104, "up": -20}),
    "forest": ("", 0.055, {"world": "forest", "eye": (31.0, 11.6, 46.6), "yaw": 88, "up": -7}),
    "coast": ("", 0.150, {"world": "coast", "eye": (12.0, 14.5, 68.0), "yaw": 40, "up": 1}),
    "rainbow": ("", 0.045, {"yaw": -76, "up": -14, "after": 1.0}),
    "meadow": ("", 0.150, {"yaw": 20, "life": 1.0}),
    "fireflies": ("", 0.600, {"yaw": 20, "life": 1.0}),
    "shoreglow": ("", 0.640, {"lake": True, "fair": 0.8}),
    "ambermoon": ("", 0.567, {"moon": True, "yaw": 78, "up": -3, "hazy": 1.0}),
    "autumn": ("", 0.120, {"world": "forest", "eye": (31.0, 11.6, 46.6), "yaw": 88, "up": -7, "day": 10}),
    "meteor": ("", 0.720, {"up": -30, "meteor": True}),
    "turning": ("", 0.150, {"yaw": 20, "turning": 1.5}),
    "endland": ("world1_", 0.25, {"world": "end", "tilt": -69, "eye": (78.0, 20.0, 80.0), "yaw": -40, "up": 12, "lift": 50.0}),
}
RELIEF_NEAR, RELIEF_REACH = 0.3, 400.0  # blocks; docs/assets/scene.js uses the same numbers
FRAMES = 24  # enough for the temporal pass to settle
TILES = ["grass_block_top", "grass_block_side", "dirt", "stone", "sand", "oak_log", "oak_leaves", "short_grass",
         "oak_planks", "glowstone", "diamond_ore", "water_still", "iron_block", "torch", "redstone_ore", "gold_block", "deepslate",
         "deepslate_iron_ore", "deepslate_copper_ore", "deepslate_gold_ore", "deepslate_redstone_ore", "deepslate_emerald_ore",
         "deepslate_lapis_ore", "deepslate_diamond_ore", "netherrack", "crimson_nylium", "crimson_nylium_side", "crimson_stem",
         "nether_wart_block", "warped_nylium", "warped_nylium_side", "warped_stem", "warped_wart_block", "shroomlight",
         "lava_still", "crimson_roots", "warped_roots", "end_stone", "purpur_block", "purpur_pillar", "obsidian", "end_stone_bricks",
         "snow", "grass_block_snow", "spruce_log", "spruce_leaves", "packed_ice", "cherry_log", "cherry_leaves", "red_sand",
         "terracotta", "orange_terracotta", "yellow_terracotta", "white_terracotta", "fern", "red_terracotta", "cobblestone",
         "spruce_planks", "redstone_lamp_on", "dirt_path_top", "stone_bricks", "moss_block", "poppy", "birch_log",
         "nether_portal", "blue_stained_glass", "ice"]
GROUP = {"oak_leaves": 10014, "short_grass": 10010, "glowstone": 10030, "diamond_ore": 10040, "redstone_ore": 10040,
         "water_still": 10001, "iron_block": 10050, "gold_block": 10050, "torch": 10031}
GROUP.update({"crimson_stem": 10042, "warped_stem": 10042, "shroomlight": 10030, "lava_still": 10002, "crimson_roots": 10010,
              "warped_roots": 10010, "purpur_block": 10051, "purpur_pillar": 10051, "obsidian": 10051})
GROUP.update({"spruce_leaves": 10014, "cherry_leaves": 10014, "redstone_lamp_on": 10030, "poppy": 10010, "fern": 10010, "nether_portal": 10030})
GROUP.update({name: 10040 for name in TILES if name.startswith("deepslate_")})
CROSSED = {"short_grass", "poppy", "fern", "crimson_roots", "warped_roots"}
CLEAR = {"nether_portal", "blue_stained_glass", "ice"}  # drawn after the water, blended
SEE_THROUGH = {None, *CLEAR, "oak_leaves", "spruce_leaves", "cherry_leaves", *CROSSED, "water_still", "torch"}
FACES = [  # normal, four corners, tangent
    ((0, 1, 0), [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)], (1, 0, 0)),
    ((0, -1, 0), [(0, 0, 1), (0, 0, 0), (1, 0, 0), (1, 0, 1)], (1, 0, 0)),
    ((0, 0, 1), [(0, 1, 1), (0, 0, 1), (1, 0, 1), (1, 1, 1)], (1, 0, 0)),
    ((0, 0, -1), [(1, 1, 0), (1, 0, 0), (0, 0, 0), (0, 1, 0)], (-1, 0, 0)),
    ((1, 0, 0), [(1, 1, 1), (1, 0, 1), (1, 0, 0), (1, 1, 0)], (0, 0, -1)),
    ((-1, 0, 0), [(0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)], (0, 0, 1)),
]
UV = [(0, 0), (0, 1), (1, 1), (1, 0)]


def build_world():
    blocks, rng = {}, np.random.default_rng(7)

    def height(x, z):
        hill = 9 * math.exp(-((x - 70) ** 2 + (z - 22) ** 2) / 260) + 6 * math.exp(-((x - 22) ** 2 + (z - 14) ** 2) / 150)
        lake = 9 * math.exp(-(((x - 38) / 1.5) ** 2 + (z - 40) ** 2) / 130)
        return int(round(8 + hill + 1.1 * math.sin(x * 0.17) + 1.1 * math.cos(z * 0.13) - lake))

    top = {(x, z): height(x, z) for x in range(SIZE) for z in range(SIZE)}
    for (x, z), h in top.items():
        for y in range(max(h - 5, 0), h + 1):
            blocks[x, y, z] = "stone" if y < h - 2 else "dirt"
        blocks[x, h, z] = "sand" if h <= 6 else "grass_block"
        for y in range(h + 1, 7):
            blocks[x, y, z] = "water_still"
        if h > 6 and rng.random() < 0.16:
            blocks[x, h + 1, z] = "short_grass"
    for x, z in [(18, 24), (56, 27), (62, 44), (12, 46), (34, 14), (74, 34), (12, 28), (84, 14), (56, 14), (44, 8)]:
        h = top[x, z]
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                for dy in range(4, 8):
                    if abs(dx) + abs(dz) + max(dy - 5, 0) * 2 < 5:
                        blocks[x + dx, h + dy, z + dz] = "oak_leaves"
        for y in range(1, 6):
            blocks[x, h + y, z] = "oak_log"
    # A small open house with a lamp, ores and metal inside.
    base = 9
    for x in range(44, 53):
        for z in range(48, 56):
            for y in range(4, base):
                blocks[x, y, z] = "stone"
            for y in range(base, base + 7):
                blocks.pop((x, y, z), None)
            blocks[x, base, z] = "oak_planks"
            blocks[x, base + 5, z] = "oak_planks"
            edge = x in (44, 52) or z == 48
            if edge and not (x == 44 and 50 < z < 53):
                for y in range(1, 5):
                    blocks[x, base + y, z] = "oak_planks" if (x, z) not in ((44, 48), (52, 48)) else "oak_log"
    blocks[48, base + 4, 50] = "glowstone"
    for i, name in enumerate(["diamond_ore", "redstone_ore", "iron_block", "gold_block"]):
        blocks[46 + i, base + 1, 49] = name
    # A closed mine far below the ground with a wall of ores.
    for x in range(30, 42):
        for y in range(-24, -17):
            for z in range(30, 40):
                if x in (30, 41) or y in (-24, -18) or z in (30, 39):
                    blocks[x, y, z] = "deepslate"
    for i, name in enumerate(["iron", "copper", "gold", "redstone", "emerald", "lapis", "diamond"]):
        for y in (-22, -21):
            blocks[32 + i, y, 30] = f"deepslate_{name}_ore"
    return blocks


def build_nether(wood):
    """Lava lake between terraces, with huge fungi and lava falls. wood is crimson or warped."""
    blocks, rng = {}, np.random.default_rng(11)
    wart = "nether_wart_block" if wood == "crimson" else "warped_wart_block"
    top = {}
    for x in range(SIZE):
        for z in range(SIZE):
            lake = 13 * math.exp(-(((x - 46) / 1.6) ** 2 + (z - 40) ** 2) / 330)
            h = int(10 + 5 * math.sin(x * 0.11 + 1) * math.cos(z * 0.09) + 2 * math.sin(x * 0.31 + z * 0.23) - lake)
            top[x, z] = h = max(h, 0)
            for y in range(max(h - 6, 0), h):
                blocks[x, y, z] = "netherrack"
            blocks[x, h, z] = f"{wood}_nylium" if h > 5 else "netherrack"
            for y in range(h + 1, 6):
                blocks[x, y, z] = "lava_still"
            if h > 5 and rng.random() < 0.12:
                blocks[x, h + 1, z] = f"{wood}_roots"
    for x, z, tall in [(17, 58, 9), (30, 63, 7), (64, 61, 11), (76, 50, 8), (22, 30, 12), (72, 22, 13), (12, 12, 9), (50, 8, 10),
                       (86, 36, 9), (35, 10, 8), (84, 70, 7)]:
        h = top[x, z]
        for y in range(1, tall + 1):
            blocks[x, h + y, z] = f"{wood}_stem"
        for dx in range(-3, 4):
            for dz in range(-3, 4):
                for dy in range(-2, 4):
                    if max(abs(dx), abs(dz)) + max(dy, 0) < 4 and (dy > -1 or max(abs(dx), abs(dz)) == 3) and (dx, dz) != (0, 0):
                        blocks[x + dx, h + tall + dy, z + dz] = "shroomlight" if rng.random() < 0.035 else wart
        blocks[x, h + tall + 1, z] = wart
    for x, z in [(38, 48), (60, 34), (26, 38), (70, 12)]:
        for y in range(top[x, z] + 1, 40):
            blocks[x, y, z] = "lava_still"
    return blocks


def build_end():
    """End stone with purpur towers and obsidian pillars."""
    blocks = {}
    for x in range(SIZE):
        for z in range(SIZE):
            h = int(9 + 2.5 * math.sin(x * 0.10) * math.cos(z * 0.12 + 1) + 1.5 * math.sin(x * 0.27 - z * 0.19))
            for y in range(max(h - 4, 0), h + 1):
                blocks[x, y, z] = "end_stone"
    for x, z, wide, tall, name in [(26, 40, 2, 22, "purpur_block"), (60, 26, 2, 30, "obsidian"), (74, 48, 1, 16, "obsidian"),
                                   (40, 14, 3, 14, "purpur_block"), (14, 18, 1, 20, "obsidian"), (52, 58, 1, 7, "purpur_block")]:
        for dx in range(-wide, wide + 1):
            for dz in range(-wide, wide + 1):
                for y in range(6, 8 + tall):
                    edge = abs(dx) == wide and abs(dz) == wide
                    blocks[x + dx, y, z + dz] = "purpur_pillar" if edge and name == "purpur_block" else name
                    if y % 6 == 3 and name == "purpur_block" and (dx, dz) in ((0, wide), (wide, 0)):
                        blocks[x + dx, y, z + dz] = "glowstone"
        if name == "purpur_block":
            for dx in range(-wide - 1, wide + 2):
                for dz in range(-wide - 1, wide + 2):
                    blocks[x + dx, 8 + tall, z + dz] = "end_stone_bricks"
    return blocks


def build_panes():
    blocks = build_world()
    for x, name in [(35, "nether_portal"), (36, "nether_portal"), (38, "blue_stained_glass"), (39, "blue_stained_glass"), (41, "ice"), (42, "ice")]:
        for y in range(8, 12):
            blocks.pop((x, y, 52), None)
            blocks[x, y, 52] = name
    return blocks


WORLDS = {"overworld": build_world, "panes": build_panes, "crimson": lambda: build_nether("crimson"), "warped": lambda: build_nether("warped"),
          "end": build_end, **test_worlds.WORLDS}


def flood(blocks, seeds):
    """Block light: spreads from the lamps and loses one level per block."""
    level, queue = dict(seeds), list(seeds)
    for cell in queue:
        for normal, _, _ in FACES:
            other = tuple(a + b for a, b in zip(cell, normal))
            if blocks.get(other) in SEE_THROUGH and level.get(other, 0) < level[cell] - 1:
                level[other] = level[cell] - 1
                queue.append(other)
    return level


def build_mesh(blocks):
    block_light = flood(blocks, {c: 15 for c, n in blocks.items() if n in ("glowstone", "redstone_lamp_on", "torch", "shroomlight", "lava_still")})
    roof = {}
    for (x, y, z), name in blocks.items():
        if name not in SEE_THROUGH:
            roof[x, z] = max(roof.get((x, z), -99), y)
    ceiling = max(roof.values()) + 2
    seeds = {(x, y, z): 15 for x in range(SIZE) for z in range(SIZE) for y in range(roof.get((x, z), 0) + 1, ceiling)}
    sky_light = flood(blocks, seeds)
    solid, water = [], []

    def solid_at(p):
        return blocks.get(p) not in SEE_THROUGH

    def quad(target, corners, normal, tangent, tile, cell, ao, tint, group):
        u0, v0 = (tile % 8) / 8, (tile // 8) / 16
        out = tuple(a + b for a, b in zip(cell, normal)) if normal != (0, 0, 0) else cell
        light = (max(block_light.get(out, 0), block_light.get(cell, 0)) * 16, sky_light.get(out, 0) * 16)
        middle = [c + 0.5 for c in cell]
        rows = []
        for corner, uv, shade in zip(corners, UV, ao):
            rows.append([*corner, *tint, shade, u0 + uv[0] / 8 * 0.998 + 0.0002, v0 + uv[1] / 16 * 0.998 + 0.0002, *light,
                         *normal, group, 0, 0, u0 + 0.0625, v0 + 0.03125, *[(m - c) * 64 for m, c in zip(middle, corner)],
                         *tangent, 1])
        order = (0, 1, 2, 0, 2, 3) if ao[0] + ao[2] >= ao[1] + ao[3] else (1, 2, 3, 1, 3, 0)
        target.extend(rows[i] for i in order)

    green = (0.49, 0.74, 0.42)
    for cell, name in blocks.items():
        group = GROUP.get(name, -1)
        if name in CROSSED:
            for a, b in (((0.1, 0.1), (0.9, 0.9)), ((0.9, 0.1), (0.1, 0.9))):
                for start, end in ((a, b), (b, a)):
                    corners = [(cell[0] + px, cell[1] + py, cell[2] + pz) for (px, pz), py in
                               ((start, 1), (start, 0), (end, 0), (end, 1))]
                    quad(solid, corners, (0, 1, 0), (1, 0, 0), TILES.index(name), cell, (1,) * 4, green if name in ("short_grass", "fern") else (1, 1, 1), group)
            continue
        for normal, corners, tangent in FACES:
            other = blocks.get(tuple(a + b for a, b in zip(cell, normal)))
            if other not in SEE_THROUGH or (other == name and name in {"water_still", *CLEAR}):
                continue
            if name == "water_still" and normal != (0, 1, 0):
                continue
            tile, tint = name, (1, 1, 1)
            if name == "grass_block":
                tile = {1: "grass_block_top", -1: "dirt"}.get(normal[1], "grass_block_side")
                tint = green if normal[1] == 1 else tint
            elif name.endswith("nylium"):
                tile = {1: name, -1: "netherrack"}.get(normal[1], name + "_side")
            elif name == "oak_leaves":
                tint = (0.40, 0.66, 0.32)
            elif name == "spruce_leaves":
                tint = (0.38, 0.60, 0.38)
            shades, placed = [], []
            for corner in corners:
                axes = [i for i in range(3) if normal[i] == 0]
                step = [0, 0, 0]
                side = [0, 0, 0]
                step[axes[0]] = 1 if corner[axes[0]] else -1
                side[axes[1]] = 1 if corner[axes[1]] else -1
                front = [c + n for c, n in zip(cell, normal)]
                a = solid_at(tuple(f + s for f, s in zip(front, step)))
                b = solid_at(tuple(f + s for f, s in zip(front, side)))
                c = solid_at(tuple(f + s + t for f, s, t in zip(front, step, side)))
                shades.append(1 - 0.2 * (3 if a and b else a + b + c))
                drop = 0.12 if name == "water_still" else 0
                placed.append((cell[0] + corner[0], cell[1] + corner[1] - drop, cell[2] + corner[2]))
            quad(water if name in {"water_still", *CLEAR} else solid, placed, normal, tangent, TILES.index(tile), cell, shades, tint, group)
    return np.array(solid, "f4"), np.array(water, "f4")


def build_atlas(jar):
    atlas = Image.new("RGBA", (128, 256))
    with zipfile.ZipFile(jar) as archive:
        for i, name in enumerate(TILES):
            tile = Image.open(io.BytesIO(archive.read(f"assets/minecraft/textures/block/{name}.png"))).convert("RGBA")
            atlas.paste(tile.crop((0, 0, 16, 16)), (i % 8 * 16, i // 8 * 16))
    return atlas


def rotation(axis, degrees):
    a, m = math.radians(degrees), np.eye(4)
    i, j = [(1, 2), (2, 0), (0, 1)][axis]
    m[i, i] = m[j, j] = math.cos(a)
    m[i, j], m[j, i] = -math.sin(a), math.sin(a)
    return m


def shift(x, y, z):
    m = np.eye(4)
    m[:3, 3] = x, y, z
    return m


# Name in the pack -> channels, moderngl type, OpenGL internal format.
FORMATS = {"RGBA16F": (4, "f2", 0x881A), "RGBA16": (4, "nu2", 0x805B), "RGB10_A2": (4, "f1", 0x8059), "R11F_G11F_B10F": (3, "f2", 0x8C3A),
           "RG16F": (2, "f2", 0x822F), "R16F": (1, "f2", 0x822D), "R8": (1, "f1", 0x8229)}


class Simulator:
    LAYOUT = "3f 4f 2f 2f 3f 3f 2f 3f 4f"
    NAMES = ["vaPosition", "vaColor", "vaUV0", "vaUV2", "vaNormal", "mc_Entity", "mc_midTexCoord", "at_midBlock", "at_tangent"]

    def __init__(self, shaders, jar, shared=None):
        """shared = another simulator that lends its context, so that two packs can be drawn in turn.
        It also lends every buffer that is alike: the same shader can be 10% slower on another piece of memory."""
        self.shaders = Path(shaders)
        self.gl = gl = shared.gl if shared else moderngl.create_context(standalone=True, require=330)
        self.worlds, self.blocks = {}, {}
        atlas = build_atlas(jar)
        self.atlas = gl.texture(atlas.size, 4, atlas.tobytes())
        self.atlas.filter = moderngl.NEAREST, moderngl.NEAREST
        with zipfile.ZipFile(jar) as archive:
            rain = Image.open(io.BytesIO(archive.read("assets/minecraft/textures/environment/rain.png"))).convert("RGBA")
        self.rain = gl.texture(rain.size, 4, rain.tobytes())
        self.rain.filter = moderngl.NEAREST, moderngl.NEAREST
        self.white = gl.texture((1, 1), 4, bytes([255] * 4))
        # The formats and sizes the pack asks for.
        code = "\n".join(p.read_text(encoding="utf-8") for p in sorted(self.shaders.glob("deferred*.fsh")))
        kinds = {int(i): FORMATS[k] for i, k in re.findall(r"const int colortex(\d)Format = (\w+);", code)}
        properties = self.shaders / "shaders.properties"
        if not properties.exists():
            properties = Path(__file__).resolve().parent.parent / "java/shaders/shaders.properties"
        shares = {int(i): (float(x), float(y)) for i, x, y in
                  re.findall(r"(?m)^size\.buffer\.colortex(\d)=(\S+) (\S+)", properties.read_text(encoding="utf-8"))}
        self.shadow_distance = float(re.search(r"const float shadowDistance = ([\d.]+)", code)[1])
        # Every buffer has two copies that swap after a pass writes them, like in OptiFine.
        self.shapes = {i: ([int(n * s) for n, s in zip((WIDTH, HEIGHT), shares.get(i, (1, 1)))], k) for i, k in kinds.items()}
        self.buffers = {i: shared.buffers[i] if shared and shared.shapes.get(i) == shape else [self.make_buffer(*shape) for _ in range(2)]
                        for i, shape in self.shapes.items()}
        self.depth, self.solid_depth = (gl.depth_texture((WIDTH, HEIGHT)) for _ in range(2))
        for d in (self.depth, self.solid_depth):
            d.compare_func, d.filter = "", (moderngl.NEAREST, moderngl.NEAREST)
        noise = Image.open(Path(__file__).resolve().parent.parent / "java/shaders/textures/noise.png").convert("RGB")
        self.noise = gl.texture(noise.size, 3, noise.tobytes())
        self.shown = gl.framebuffer([gl.texture((WIDTH, HEIGHT), 4)])
        self.times = {}
        res = int(re.search(r"const int shadowMapResolution = (\d+)", code)[1])
        self.maps = [gl.depth_texture((res, res)) for _ in range(2)]
        for m in self.maps:
            m.compare_func, m.filter = "<=", (moderngl.LINEAR, moderngl.LINEAR)
        self.tint = gl.texture((res, res), 4)
        self.shadow_frames = [gl.framebuffer([self.tint], m) for m in self.maps]
        self.programs = {}
        if shared:
            self.depth, self.solid_depth, self.shown = shared.depth, shared.solid_depth, shared.shown
            if shared.maps[0].size == (res, res):
                self.maps, self.tint, self.shadow_frames = shared.maps, shared.tint, shared.shadow_frames

    def make_buffer(self, size, kind):
        channels, dtype, internal = kind
        texture = self.gl.texture(size, channels, dtype=dtype, internal_format=internal)
        texture.filter = moderngl.LINEAR, moderngl.LINEAR
        texture.repeat_x = texture.repeat_y = False
        return texture

    def targets(self, name):
        text = resolve.preprocess((self.shaders / f"{name}.fsh").read_text(encoding="utf-8"), {})
        return [int(i) for i in re.search(r"/\* RENDERTARGETS: ([\d,]+) \*/", text)[1].split(",")]

    def bind(self, name):
        """Gives every sampler of a program its own unit, as the game does."""
        textures = {f"colortex{i}": pair[0] for i, pair in self.buffers.items()}
        textures.update(gtexture=self.atlas, noisetex=self.noise, depthtex0=self.depth, depthtex1=self.solid_depth,
                        depthtex2=self.solid_depth, shadowtex0=self.maps[0], shadowtex1=self.maps[1], shadowcolor0=self.tint)
        units = {}
        for unit, (key, texture) in enumerate(textures.items()):
            texture.use(unit)
            units[key] = unit
        return units

    def program(self, name):
        if name not in self.programs:
            text = [(self.shaders / f"{name}.{e}").read_text(encoding="utf-8") for e in ("vsh", "fsh")]
            # moderngl passes sources as one string, so OptiFine's file markers are not valid here.
            text = [re.sub(r"(?m)^#line.*$", "", part) for part in text]
            # The mesh stores light levels as floats; the game sends integers.
            text[0] = text[0].replace("in ivec2 vaUV2;", "in vec2 flUV2;\n#define vaUV2 ivec2(flUV2 + 0.5)")
            self.programs[name] = self.gl.program(vertex_shader=text[0], fragment_shader=text[1],
                                                  fragment_outputs={f"outColor{i}": i for i in range(3)
                                                                    if f"out vec4 outColor{i}" in text[1]})
        return self.programs[name]

    def draw(self, name, buffer, values, layout=None, names=None, mode=moderngl.TRIANGLES):
        if buffer is None:
            return
        program = self.program(name)
        for key in program:
            item = program[key]
            if not isinstance(item, moderngl.Uniform):
                continue
            if key not in values:
                raise KeyError(f"{name} needs {key}")
            value = values[key]
            if isinstance(value, np.ndarray):
                item.write(value.T.astype("f4").tobytes())
            else:
                item.value = value
        parts, used = [], []
        for part, attribute in zip((layout or self.LAYOUT).split(), names or self.NAMES):
            attribute = "flUV2" if attribute == "vaUV2" else attribute
            present = attribute in program
            parts.append(part if present else f"{int(part[0]) * 4}x")
            used += [attribute] if present else []
        self.gl.vertex_array(program, [(buffer, " ".join(parts), *used)]).render(mode)

    def rain_sheets(self, blocks, eye, lift):
        """The sheets of LevelRenderer.renderSnowAndRain: one per column, turned to the player, ending on the ground."""
        roof = {}
        for (x, y, z), name in blocks.items():
            if name not in ("short_grass", "fern"):
                roof[x, z] = max(roof.get((x, z), -99), y + 1)
        rows, reach = [], 10
        cx, cy, cz = (math.floor(v) for v in eye)
        for x in range(cx - reach, cx + reach + 1):
            for z in range(cz - reach, cz + reach + 1):
                bottom, top = max(cy - reach, roof.get((x, z), cy - reach)), max(cy + reach, roof.get((x, z), 0))
                dx, dz = x + 0.5 - eye[0], z + 0.5 - eye[2]
                away = math.hypot(dx, dz)
                if bottom >= top or away < 1e-3:
                    continue
                sx, sz = -dz / away / 2, dx / away / 2
                fade = (1 - min(away / reach, 1) ** 2) * 0.5 + 0.5
                corners = [(x + 0.5 - sx, top, z + 0.5 - sz, 0, bottom / 4), (x + 0.5 + sx, top, z + 0.5 + sz, 1, bottom / 4),
                           (x + 0.5 + sx, bottom, z + 0.5 + sz, 1, top / 4), (x + 0.5 - sx, bottom, z + 0.5 - sz, 0, top / 4)]
                for i in (0, 1, 2, 0, 2, 3):
                    rows.append([*corners[i][:3], 1, 1, 1, fade, *corners[i][3:]])
        return self.gl.buffer(np.array(rows, "f4").tobytes())

    @staticmethod
    def storm_hash(x, y):
        q = np.modf(np.array([x, y, x]) * 0.1031)[0]
        q += np.dot(q, q[[1, 2, 0]] + 33.33)
        return math.modf((q[0] + q[1]) * q[2])[0]

    def meteor_time(self, view):
        """Clock time at which shootingStar() in lib/wonders.glsl draws closest to the middle of the picture."""
        noise, best = self.storm_hash, []
        for turn in range(1, 299):
            if noise(turn, 43.0) <= 0.55:
                heading, height = noise(turn, 47.0) * 2 * math.pi, 0.35 + 0.40 * noise(turn, 53.0)
                flat = math.sqrt(1 - height * height)
                start = np.array([math.cos(heading) * flat, height, math.sin(heading) * flat])
                best.append((np.dot(start, view[2, :3]), turn * 12.0 + 10.8 * noise(turn, 41.0) + 0.55))
        return min(best)[1]

    def strike_time(self, wanted, view, moment):
        """Clock time at which farStrike() in lib/storm.glsl is `moment` seconds old, closest to where the camera looks."""
        noise = self.storm_hash
        ahead = -view[2, :3]
        heading, best = math.atan2(ahead[2], ahead[0]) + wanted, []
        for turn in range(20, 1100):
            if noise(turn, 7.0) <= 0.62:
                gap = (noise(turn, 11.0) * 2 * math.pi - heading + math.pi) % (2 * math.pi) - math.pi
                best.append((abs(gap), turn * 3.1 + 1.4 * noise(turn, 3.0) + moment))
        return min(best)[1]

    def matrices(self, angle, options):
        eye, yaw, pitch = np.array([40.0, 14.5, 80.0]), 4.0, 6.0
        if options.get("close"):
            eye, yaw, pitch = np.array([55.5, 11.8, 62.5]), -22.0, 6.0
        elif options.get("lake"):
            eye, yaw, pitch = np.array([40.0, 10.6, 57.5]), -12.0, 9.0
        elif options.get("diving"):
            eye, yaw, pitch = np.array([42.0, 4.2, 44.0]), -20.0, -6.0
        elif options.get("mine"):
            eye, yaw, pitch = np.array([33.2, -20.6, 35.4]), 28.0, 4.0
        elif options.get("eye"):
            eye = np.array(options["eye"])
        elif options.get("moon"):
            eye, yaw, pitch = np.array([17.5, 10.8, 38.5]), 80.0, 0.0
        yaw, pitch = options.get("yaw", yaw), options.get("up", pitch)
        # The world of the test scene is small; lift it to a normal sea level.
        lift = np.array([0.0, options.get("lift", 57.0), 0.0])
        view = rotation(0, pitch) @ rotation(1, yaw)
        f, near, reach = 1 / math.tan(math.radians(35)), 0.05, FAR * 4
        projection = np.array([[f * HEIGHT / WIDTH, 0, 0, 0], [0, f, 0, 0],
                               [0, 0, -(reach + near) / (reach - near), -2 * reach * near / (reach - near)], [0, 0, -1, 0]])
        # sunAngle 0 = sunrise in the east (+x), 0.25 = noon. The path is tilted by sunPathRotation.
        around, tilt = 2 * math.pi * angle, math.radians(options.get("tilt", -30))
        sun = np.array([math.cos(around), math.sin(around) * math.cos(tilt), -math.sin(around) * math.sin(tilt)])
        light = sun if angle < 0.5 else -sun
        side = np.cross([0, 0, 1.0], light)
        side /= np.linalg.norm(side)
        turn = np.eye(4)
        turn[:3, :3] = [side, np.cross(light, side), light]
        shadow_view = shift(0, 0, -100) @ turn
        shadow_projection = np.diag([1 / self.shadow_distance, 1 / self.shadow_distance, -2 / 255.95, 1.0])
        shadow_projection[2, 3] = -256.05 / 255.95
        return eye, eye + lift, view, projection, sun, light, shadow_view, shadow_projection

    def render(self, prefix, angle, options):
        gl = self.gl
        world_name = options.get("world", "overworld")
        if world_name not in self.worlds:
            self.blocks[world_name] = WORLDS[world_name]()
            parts = build_mesh(self.blocks[world_name])
            self.worlds[world_name] = {n: gl.buffer(p.tobytes()) if p.size else None for n, p in zip(("solid", "water"), parts)}
        self.meshes = self.worlds[world_name]
        eye, camera, view, projection, sun, light, shadow_view, shadow_projection = self.matrices(angle, options)
        rain = options.get("rain", 0.0)
        sheets = self.rain_sheets(self.blocks[world_name], eye, options.get("lift", 57.0)) if rain and not options.get("dry") else None
        clock = self.strike_time(options.get("aside", 0.25), view, options["strike"]) if "strike" in options else 60.0
        if options.get("meteor"):
            clock = self.meteor_time(view)
        values = {
            "modelOffset": tuple(-eye), "chunkOffset": tuple(-eye), "textureMatrix": np.eye(4),
            "colorModulator": (1, 1, 1, 1), "alphaTestRef": 0.1, "entityColor": (0, 0, 0, 0),
            "sunPosition": tuple(view[:3, :3] @ sun * 100), "shadowLightPosition": tuple(view[:3, :3] @ light * 100),
            "sunAngle": angle, "rainStrength": rain, "wetness": rain, "moonPhase": 0,
            "isEyeInWater": int(bool(options.get("diving"))), "far": FAR, "darknessFactor": 0.0, "darknessLightFactor": 0.0,
            "blindness": 0.0, "nightVision": 0.0, "screenBrightness": 0.5, "cameraPosition": tuple(camera),
            "previousCameraPosition": tuple(camera), "eyeBrightnessSmooth": (0, 0 if options.get("mine") else 240), "flCold": options.get("cold", 0.0),
            "flRain": float(not options.get("dry")), "flFlash": options.get("flash", 0.0), "flStorm": float("strike" in options and not options.get("calm")),
            "flAfterRain": max(rain, options.get("after", 0.0)), "flFireflies": options.get("life", 0.0), "worldDay": options.get("day", 0),
            "worldTime": int(angle * 24000), "frameTime": 1 / 60, "flDry": options.get("dry air", 0.0), "flHumid": options.get("humid", 0.0),
            "flHazy": options.get("hazy", 0.5), "flFair": options.get("fair", 0.5),
            "flThunder": float("strike" in options or bool(options.get("thunder"))),
            **{n: float(options.get("biome") == n) for n in ("flCrimson", "flWarped", "flSoul", "flAsh")},
            "gbufferModelView": view, "gbufferModelViewInverse": np.linalg.inv(view), "gbufferPreviousModelView": view,
            "gbufferProjection": projection, "gbufferProjectionInverse": np.linalg.inv(projection),
            "gbufferPreviousProjection": projection, "shadowModelView": shadow_view, "shadowProjection": shadow_projection,
            "shadowModelViewInverse": np.linalg.inv(shadow_view), "normalMatrix": view[:3, :3],
            "viewWidth": WIDTH, "viewHeight": HEIGHT,
        }
        full = gl.buffer(np.array([[0, 0, 0, 0, 0], [1, 0, 0, 1, 0], [0, 1, 0, 0, 1], [1, 1, 0, 1, 1]], "f4").tobytes())
        screen = {"modelViewMatrix": np.eye(4), "projectionMatrix": shift(-1, -1, 0) @ np.diag([2.0, 2.0, 1.0, 1.0])}

        def timed(name, action):
            query = gl.query(time=True)
            with query:
                action()
            self.times.setdefault(name, []).append(query.elapsed / 1e6)

        def full_screen(name, target=None):
            if not (self.shaders / f"{prefix}{name}.fsh").exists():
                return
            gl.disable(moderngl.DEPTH_TEST)
            ids = [] if target else self.targets(prefix + name)
            code = (self.shaders / f"{prefix}{name}.fsh").read_text(encoding="utf-8")
            smooth = re.search(r"(?m)^#define TAA\b", code) is not None
            for i in re.findall(r"colortex(\d)MipmapEnabled = true", code):
                if name == "composite5" or i == ("0" if smooth else "6"):
                    continue  # behind an #ifdef that is off here
                texture = self.buffers[int(i)][0]
                timed("mipmaps", texture.build_mipmaps)
                texture.filter = moderngl.LINEAR_MIPMAP_LINEAR, moderngl.LINEAR
            frame = target or gl.framebuffer([self.buffers[i][1] for i in ids])
            frame.use()
            units = self.bind(name)
            timed(name, lambda: self.draw(prefix + name, full, {**values, **screen, **units}, "3f 2f",
                                          ["vaPosition", "vaUV0"], moderngl.TRIANGLE_STRIP))
            for i in ids:
                self.buffers[i].reverse()
            gl.enable(moderngl.DEPTH_TEST)

        gl.framebuffer(self.buffers[6]).clear()  # no scene starts with the picture of another
        for index in range(FRAMES):
            values.update(frameCounter=index, frameTimeCounter=clock + (index - FRAMES) / 60)
            if "turning" in options:  # degrees the view has turned since the last picture
                a = math.radians(options["turning"])
                values["gbufferPreviousModelView"] = view @ np.array([[math.cos(a), 0, math.sin(a), 0], [0, 1, 0, 0], [-math.sin(a), 0, math.cos(a), 0], [0, 0, 0, 1]])
            world = {**values, "modelViewMatrix": view, "projectionMatrix": projection}
            gl.enable(moderngl.DEPTH_TEST)
            gl.disable(moderngl.CULL_FACE)
            if (self.shaders / f"{prefix}shadow.fsh").exists():
                from_sun = {**values, "modelViewMatrix": shadow_view, "projectionMatrix": shadow_projection, "gtexture": 0, "noisetex": 1}
                self.atlas.use(0)
                self.noise.use(1)
                # The second map, without water, only exists when a program reads it, like in OptiFine.
                both = "shadowtex1" in self.program(prefix + "gbuffers_terrain")
                for frame, parts in [(self.shadow_frames[1], ["solid"]), (self.shadow_frames[0], ["solid", "water"])] if both else [(self.shadow_frames[0], ["solid"])]:
                    frame.use()
                    frame.clear(1, 1, 1, 1, depth=1)
                    for part in parts:
                        timed("shadow", lambda: self.draw(prefix + "shadow", self.meshes[part], from_sun))
            gl.framebuffer([self.buffers[0][0]], self.depth).clear(0, 0, 0, 1, depth=1)
            gl.framebuffer([self.buffers[1][0]]).clear(0.5, 0.5, 0, 0)
            gl.framebuffer([self.buffers[2][0]]).clear(0, 0, 0, 0)
            gl.framebuffer([self.buffers[i][0] for i in self.targets(prefix + "gbuffers_terrain")], self.depth).use()
            units = self.bind("terrain")
            timed("terrain", lambda: self.draw(prefix + "gbuffers_terrain", self.meshes["solid"], {**world, **units}))
            # The copy needs colour attachments too; the spare half of buffer 0 serves as one.
            gl.copy_framebuffer(gl.framebuffer([self.buffers[0][1]], self.solid_depth),
                                gl.framebuffer([self.buffers[0][0]], self.depth))
            if index == 0 and not np.frombuffer(self.solid_depth.read(), "u4").any():
                raise RuntimeError("The depth copy failed")
            full_screen("deferred")
            full_screen("deferred1")
            gl.framebuffer([self.buffers[0][0], self.buffers[2][0]], self.depth).use()
            gl.enable(moderngl.BLEND)
            units = self.bind("water")
            timed("water", lambda: self.draw(prefix + "gbuffers_water", self.meshes["water"], {**world, **units}))
            if sheets:
                frame = gl.framebuffer([self.buffers[0][0]], self.depth)
                frame.depth_mask = False
                frame.use()
                gl.blend_func = moderngl.ONE, moderngl.ONE
                units = self.bind("weather")
                self.rain.use(units["gtexture"])
                timed("weather", lambda: self.draw(prefix + "gbuffers_weather", sheets, {**world, **units}, "3f 4f 2f", self.NAMES[:3]))
                gl.blend_func = moderngl.SRC_ALPHA, moderngl.ONE_MINUS_SRC_ALPHA
            gl.disable(moderngl.BLEND)
            for name in ("composite", "composite1", "composite3", "composite4", "composite5", "composite6"):
                full_screen(name)
            full_screen("final", self.shown)
        if gl.error != "GL_NO_ERROR":
            raise RuntimeError(gl.error)
        for i in (0, 6):  # the picture, and the one TAA keeps
            hdr = np.frombuffer(gl.framebuffer([self.buffers[i][0]]).read(components=3, dtype="f2"), "f2")
            if not np.isfinite(hdr).all():
                raise RuntimeError(f"colortex{i} holds NaN or infinite values")
        self.camera = view[:3, :3], projection
        return Image.frombytes("RGB", (WIDTH, HEIGHT), self.shown.read(components=3)).transpose(Image.FLIP_TOP_BOTTOM)

    def relief(self):
        """Distance and facing of every pixel of the last picture, for effects that light it afterwards.

        red and the high half of green: 12 bit distance, NEAR * (REACH / NEAR) ^ value
        low half of green: 0 sky, 1..6 block side +x -x +y -y +z -z, 7 plant or edge, 8 water
        """
        view, projection = self.camera
        shape = (HEIGHT, WIDTH)
        first, second = (np.frombuffer(d.read(alignment=1), "f4").reshape(shape).astype("f8") for d in (self.depth, self.solid_depth))
        away = projection[2, 3] / (first * 2 - 1 + projection[2, 2])
        x = (np.arange(WIDTH) + 0.5) / WIDTH * 2 - 1
        y = (np.arange(HEIGHT) + 0.5) / HEIGHT * 2 - 1
        place = np.dstack([x[None, :] * away / projection[0, 0], y[:, None] * away / projection[1, 1], -away])

        def slope(axis):
            # The smaller of both neighbours, so that outlines keep the side they belong to.
            step = np.diff(place, axis=axis, append=np.take(place, [-1], axis))
            back = np.roll(step, 1, axis)
            return np.where((np.abs(step[..., 2]) < np.abs(back[..., 2]))[..., None], step, back)

        normal = np.cross(slope(1), slope(0)) @ view  # view is a rotation, so this turns it back to the world
        normal /= np.linalg.norm(normal, axis=2, keepdims=True) + 1e-12
        axis = np.abs(normal).argmax(2)
        part = np.take_along_axis(normal, axis[..., None], 2)[..., 0]
        kind = np.where(np.abs(part) > 0.93, axis * 2 + 1 + (part < 0), 7)
        kind = np.where(first < second - 1e-7, 8, kind)
        kind = np.where(first >= 1, 0, kind).astype("u2")
        value = np.clip(np.log(np.maximum(away, 1e-3) / RELIEF_NEAR) / math.log(RELIEF_REACH / RELIEF_NEAR), 0, 1)
        value = np.where(first >= 1, 4095, value * 4095).astype("u2")
        packed = np.dstack([value >> 4, (value & 15) << 4 | kind, np.zeros_like(kind)]).astype("u1")
        return Image.fromarray(packed[::-1])


def main():
    shaders, jar, output, *names = sys.argv[1:]
    simulator = Simulator(shaders, jar)
    Path(output).mkdir(parents=True, exist_ok=True)
    for name in names or SCENES:
        image = simulator.render(*SCENES[name])
        image.save(Path(output) / f"{name}.png")
        light = np.asarray(image.convert("L"))
        print(f"{name:8} mean {light.mean():5.1f}  darkest 1% {np.percentile(light, 1):5.1f}  brightest 1% {np.percentile(light, 99):5.1f}")
        cost = {k: float(np.median(v)) for k, v in simulator.times.items()}
        print("         ms: " + "  ".join(f"{k} {v:.2f}" for k, v in cost.items()) + f"  | total {sum(cost.values()):.2f}")
        simulator.times.clear()


if __name__ == "__main__":
    main()
