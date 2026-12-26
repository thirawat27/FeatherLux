"""Draws the pack's own noise texture (java/shaders/textures/noise.png).

red    random lattice
green  the same lattice read at (+37, +17), so one lookup gives two layers of 3D noise
blue   seamless soft pattern, ranked so every value is equally common

Run:  python tools/build_noise.py      (needs numpy and pillow)
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
TARGET = Path(__file__).resolve().parent.parent / "java/shaders/textures/noise.png"


def gradient_noise(rng, cells):
    """Seamless gradient noise with the given number of cells per side."""
    angle = rng.random((cells, cells)) * 2 * np.pi
    pos = (np.arange(SIZE) + 0.5) / SIZE * cells
    cell = np.floor(pos).astype(int)
    f = pos - cell
    ease = f ** 3 * (f * (f * 6 - 15) + 10)
    out = np.zeros((SIZE, SIZE))
    for dy in (0, 1):
        for dx in (0, 1):
            a = angle[np.ix_((cell + dy) % cells, (cell + dx) % cells)]
            dot = np.cos(a) * (f[None, :] - dx) + np.sin(a) * (f[:, None] - dy)
            wy = ease if dy else 1 - ease
            wx = ease if dx else 1 - ease
            out += dot * wy[:, None] * wx[None, :]
    return out


def main():
    rng = np.random.default_rng(20261)
    red = rng.integers(0, 256, (SIZE, SIZE))
    green = np.roll(red, (-17, -37), (0, 1))
    soft = sum(gradient_noise(rng, 5 * 2 ** i) * 0.5 ** i for i in range(4))
    rank = soft.ravel().argsort().argsort().reshape(soft.shape)
    blue = rank * 256 // rank.size
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.dstack([red, green, blue]).astype("uint8")).save(TARGET, optimize=True)
    TARGET.with_name("noise.png.mcmeta").write_text('{"texture": {"blur": true, "clamp": false}}\n', encoding="utf-8", newline="\n")
    print("Noise texture written.")


if __name__ == "__main__":
    main()
