"""More places for render_scene.py: every function returns {(x, y, z): block name} for one small world."""
import math

import numpy as np

SIZE = 96  # blocks per side


def ground(height, skin, under="dirt", deep="stone", water=None):
    """Fills columns up to height(x, z). skin(x, z, h) names the top block; water is the level of the sea."""
    blocks, top = {}, {}
    for x in range(SIZE):
        for z in range(SIZE):
            top[x, z] = h = max(int(round(height(x, z))), 0)
            for y in range(max(h - 6, 0) if h < 11 else 0, h):
                blocks[x, y, z] = under if y > h - 3 else deep
            blocks[x, h, z] = skin(x, z, h)
            if water is not None:
                for y in range(h + 1, water + 1):
                    blocks[x, y, z] = "water_still"
    return blocks, top


def ball(blocks, centre, wide, tall, name, rng, ragged=0.25):
    cx, cy, cz = centre
    for dx in range(-wide, wide + 1):
        for dy in range(-tall, tall + 1):
            for dz in range(-wide, wide + 1):
                far = (dx * dx + dz * dz) / (wide + 0.4) ** 2 + dy * dy / (tall + 0.4) ** 2
                if far < 1 and (far < 0.72 or rng.random() > ragged):
                    blocks.setdefault((cx + dx, cy + dy, cz + dz), name)


def house(blocks, x0, z0, wide, deep, base, wall, frame, roof, lamp="redstone_lamp_on"):
    """A closed house with a stepped roof along x and glowing windows."""
    for x in range(x0, x0 + wide):
        for z in range(z0, z0 + deep):
            for y in range(base - 5, base + 1):
                blocks[x, y, z] = "cobblestone"
            for y in range(base + 1, base + 12):
                blocks.pop((x, y, z), None)
            edge = x in (x0, x0 + wide - 1) or z in (z0, z0 + deep - 1)
            corner = x in (x0, x0 + wide - 1) and z in (z0, z0 + deep - 1)
            if edge:
                for y in range(1, 5):
                    middle = y in (2, 3) and ((x - x0) % 4 == 2 and z in (z0, z0 + deep - 1) or (z - z0) % 4 == 2 and x in (x0, x0 + wide - 1))
                    blocks[x, base + y, z] = frame if corner else lamp if middle and y == 2 else wall
    for step in range((deep + 3) // 2):
        for x in range(x0 - 1, x0 + wide + 1):
            for z in (z0 - 1 + step, z0 + deep - step):
                blocks[x, base + 5 + step, z] = roof
        for x in (x0, x0 + wide - 1):
            for z in range(z0 + step, z0 + deep - step):
                blocks.setdefault((x, base + 5 + step, z), wall)


def snow():
    """A frozen valley with spruces, a pond of ice and a cabin with lit windows."""
    rng = np.random.default_rng(21)

    def height(x, z):
        rim = 11 * (1 - math.exp(-((x - 48) ** 2) / 900)) + 5 * math.exp(-((x - 60) ** 2 + (z - 8) ** 2) / 180)
        return 7 + rim + 1.2 * math.sin(x * 0.21 + z * 0.07) + 1.1 * math.cos(z * 0.17) - 4 * math.exp(-(((x - 44) / 1.5) ** 2 + (z - 44) ** 2) / 90)

    blocks, top = ground(height, lambda x, z, h: "packed_ice" if h <= 5 else "snow")
    for cell in [c for c, n in blocks.items() if n == "packed_ice"]:
        x, _, z = cell
        for y in range(top[x, z], 6):
            blocks[x, y, z] = "packed_ice"
    placed = []
    for _ in range(420):
        x, z = (int(v) for v in rng.integers(4, SIZE - 4, 2))
        if top[x, z] < 7 or abs(x - 46) < 9 and 26 < z < 84 or any(abs(x - a) + abs(z - b) < 6 for a, b in placed):
            continue
        placed.append((x, z))
        h, tall = top[x, z], int(rng.integers(8, 15))
        for y in range(1, tall):
            blocks[x, h + y, z] = "spruce_log"
        for y in range(2, tall + 2):
            left = tall + 1 - y
            wide = min(3, (left + 1) // 3 + (left % 2))
            for dx in range(-wide, wide + 1):
                for dz in range(-wide, wide + 1):
                    if abs(dx) + abs(dz) <= wide + (wide > 2):
                        cell = (x + dx, h + y, z + dz)
                        blocks.setdefault(cell, "spruce_leaves")
                        if (abs(dx) + abs(dz) >= wide - 1 or left < 2) and rng.random() < 0.5:
                            blocks.setdefault((x + dx, h + y + 1, z + dz), "snow")
    house(blocks, 50, 26, 9, 7, top[54, 30], "spruce_planks", "spruce_log", "snow")
    return blocks


def cherry():
    """A stream through a cherry grove."""
    rng = np.random.default_rng(5)
    stream = lambda z: 46 + 9 * math.sin(z * 0.075 + 0.4)

    def height(x, z):
        away = abs(x - stream(z))
        return 3.4 + min(away * 0.75, 5.5) + 4 * (1 - math.exp(-max(away - 14, 0) ** 2 / 300)) + 0.9 * math.sin(x * 0.2 + z * 0.13)

    blocks, top = ground(height, lambda x, z, h: "sand" if h <= 6 else "grass_block", water=6)
    placed = []
    for _ in range(300):
        x, z = (int(v) for v in rng.integers(5, SIZE - 5, 2))
        if top[x, z] < 8 or any(abs(x - a) + abs(z - b) < 11 for a, b in placed) or (abs(x - 47) < 6 and z > 66):
            continue
        placed.append((x, z))
        h, tall = top[x, z], int(rng.integers(5, 8))
        lean = 1 if x < stream(z) else -1
        for y in range(1, tall + 1):
            blocks[x + lean * (y > tall - 2), h + y, z] = "cherry_log"
        ball(blocks, (x + lean, h + tall + 1, z), 4, 2, "cherry_leaves", rng)
        ball(blocks, (x + lean * 2, h + tall + 3, z), 2, 1, "cherry_leaves", rng)
        for _ in range(12):
            a, b = x + lean + int(rng.integers(-4, 5)), z + int(rng.integers(-4, 5))
            blocks.setdefault((a, h + tall - 1, b), "cherry_leaves")
    for (x, z), h in top.items():
        if h > 6 and rng.random() < 0.20:
            blocks.setdefault((x, h + 1, z), "short_grass" if rng.random() < 0.8 else "poppy")
    return blocks


def canyon():
    """Banded clay towers above red sand, with a shallow river."""
    rng = np.random.default_rng(3)
    bands = ["terracotta", "orange_terracotta", "orange_terracotta", "terracotta", "yellow_terracotta", "terracotta",
             "white_terracotta", "orange_terracotta", "terracotta", "red_terracotta", "orange_terracotta"]
    towers = [(16, 20, 13, 25), (38, 8, 10, 21), (72, 12, 14, 27), (88, 40, 12, 24), (8, 52, 12, 22), (70, 38, 5, 18),
              (30, 34, 5, 16), (86, 72, 10, 20), (4, 82, 9, 19)]

    def height(x, z):
        h = 7.6 + 1.2 * math.sin(x * 0.13 + 2) * math.cos(z * 0.11)
        river = abs(x - 50 - 8 * math.sin(z * 0.07))
        h -= 4.5 * math.exp(-river * river / 22)
        for cx, cz, wide, tall in towers:
            far = math.hypot(x - cx, z - cz) + 1.6 * math.sin(x * 0.55 + cz) + 1.6 * math.cos(z * 0.5 + cx)
            h = max(h, tall if far < wide * 0.62 else tall * 0.66 if far < wide * 0.82 else tall * 0.42 if far < wide else 0)
        return h

    blocks, top = ground(height, lambda x, z, h: "red_sand" if h < 10 else bands[h % len(bands)], under="red_sand", deep="terracotta", water=5)
    for (x, z), h in top.items():
        if h >= 10:
            for y in range(4, h):
                blocks[x, y, z] = bands[y % len(bands)]
        elif h > 6 and rng.random() < 0.02:
            blocks[x, h + 1, z] = "fern"
    return blocks


def village():
    """Houses with lit windows along a path, and lamp posts."""
    rng = np.random.default_rng(9)
    path = lambda z: 46 + 3.5 * math.sin(z * 0.09)

    def height(x, z):
        far = max(abs(x - 46) - 24, 0) + max(18 - z, 0) * 0.8
        return 8 + 9 * (1 - math.exp(-far * far / 260)) + 0.4 * math.sin(x * 0.3) * math.cos(z * 0.24)

    blocks, top = ground(height, lambda x, z, h: ("dirt_path_top" if rng.random() < 0.8 else "cobblestone")
                         if abs(x - path(z)) < 2.4 and z > 14 else "grass_block")
    places = [(28, 60, 11, 8, "oak_planks", "oak_log"), (54, 52, 12, 9, "spruce_planks", "spruce_log"), (27, 38, 10, 9, "cobblestone", "oak_log"),
              (56, 30, 10, 8, "oak_planks", "oak_log"), (30, 18, 12, 8, "spruce_planks", "spruce_log"), (54, 14, 9, 7, "oak_planks", "oak_log")]
    for x, z, wide, deep, wall, frame in places:
        house(blocks, x, z, wide, deep, 8, wall, frame, "cobblestone" if wall == "spruce_planks" else "spruce_planks")
    for i, z in enumerate(range(20, 80, 11)):
        x = int(path(z)) + (5 if i % 2 else -5)
        for y in range(1, 4):
            blocks[x, top[x, z] + y, z] = "spruce_log"
        blocks[x, top[x, z] + 4, z] = "redstone_lamp_on"
    for x, z in [(18, 72), (76, 66), (14, 46), (80, 40), (18, 26), (74, 20), (44, 6)]:
        h = top[x, z]
        for y in range(1, 6):
            blocks[x, h + y, z] = "oak_log"
        ball(blocks, (x, h + 6, z), 3, 2, "oak_leaves", rng)
    for (x, z), h in top.items():
        if blocks.get((x, h, z)) == "grass_block" and rng.random() < 0.13:
            blocks.setdefault((x, h + 1, z), "short_grass" if rng.random() < 0.85 else "poppy")
    return blocks


def forest():
    """Tall trees over moss and ferns, with gaps for the low sun."""
    rng = np.random.default_rng(14)
    blocks, top = ground(lambda x, z: 8 + 1.8 * math.sin(x * 0.12) * math.cos(z * 0.1) + 1.2 * math.sin(x * 0.05 + z * 0.17),
                         lambda x, z, h: "moss_block" if rng.random() < 0.35 else "grass_block")
    placed = []
    for _ in range(900):
        x, z = (int(v) for v in rng.integers(3, SIZE - 3, 2))
        if any(math.hypot(x - a, z - b) < 6.5 for a, b in placed) or abs(z - 48) < 3 and x > 30:
            continue
        placed.append((x, z))
        h, tall = top[x, z], int(rng.integers(11, 17))
        log = "birch_log" if rng.random() < 0.4 else "oak_log"
        for y in range(1, tall):
            blocks[x, h + y, z] = log
            if log == "oak_log" and y < 11:
                for dx, dz in ((1, 0), (0, 1), (1, 1)):
                    blocks[x + dx, h + y, z + dz] = log
        ball(blocks, (x, h + tall, z), 3, 2, "oak_leaves", rng, 0.5)
    for (x, z), h in top.items():
        if rng.random() < 0.30:
            blocks.setdefault((x, h + 1, z), "fern" if rng.random() < 0.6 else "short_grass" if rng.random() < 0.9 else "poppy")
    return blocks


def coast():
    """Cliffs and a stone arch in a bright sea, with a lighthouse."""
    rng = np.random.default_rng(17)

    def height(x, z):
        shore = 34 + 9 * math.sin(z * 0.07) + 3 * math.sin(z * 0.23)
        land = x - shore
        cliff = 14 / (1 + math.exp(-(land - 10 - 5 * math.sin(z * 0.13)) * 0.8)) / (1 + math.exp((z - 50 - 3 * math.sin(x * 0.2)) * 0.45))
        rock = 13 * math.exp(-((x - 24) ** 2 + (z - 22) ** 2) / 26) + 9 * math.exp(-((x - 12) ** 2 + (z - 48) ** 2) / 14)
        return max(min(7.4 + land * 0.17, 8.6 + 0.03 * land), 0.8) + cliff + rock

    blocks, top = ground(height, lambda x, z, h: "sand" if h < 9 else "stone" if x < 34 or 9 < h < 17 and rng.random() < 0.6 else "grass_block",
                         under="stone", water=6)
    # A tunnel through the rock makes the arch.
    for x in range(18, 31):
        for z in range(20, 25):
            for y in range(4, 13 - abs(z - 22)):
                if y > top[x, z]:
                    continue
                blocks[x, y, z] = "water_still" if y < 7 else None
    blocks = {c: n for c, n in blocks.items() if n}
    cx, cz = 60, 30
    base = top[cx, cz]
    for y in range(1, 17):
        wide = 3 if y < 6 else 2
        for dx in range(-wide, wide + 1):
            for dz in range(-wide, wide + 1):
                if abs(dx) + abs(dz) <= wide + 1:
                    blocks[cx + dx, base + y, cz + dz] = "white_terracotta" if y // 4 % 2 == 0 else "stone_bricks"
    for dx in range(-3, 4):
        for dz in range(-3, 4):
            blocks[cx + dx, base + 17, cz + dz] = "stone_bricks"
            if max(abs(dx), abs(dz)) < 2:
                blocks[cx + dx, base + 18, cz + dz] = blocks[cx + dx, base + 19, cz + dz] = "glowstone"
            if max(abs(dx), abs(dz)) < 3:
                blocks[cx + dx, base + 20, cz + dz] = "spruce_planks"
    for (x, z), h in top.items():
        if blocks.get((x, h, z)) == "grass_block" and rng.random() < 0.18:
            blocks.setdefault((x, h + 1, z), "short_grass" if rng.random() < 0.9 else "poppy")
    return blocks


WORLDS = {"snow": snow, "cherry": cherry, "canyon": canyon, "village": village, "forest": forest, "coast": coast}
