"""Draws two versions of the pack in turn and compares the time of every pass and the finished pictures.

The clock of a graphics card drifts, so numbers from two separate runs say little. Here both versions share
every round, and a change only counts when it is clearly bigger than the spread between the rounds.

    python tools/compare_speed.py GAME_JAR [--old REF] [--profile LOW] [--set NAME ...] [--old-set NAME ...]
                                  [--size 1920x1080] [--rounds 6] [--save FOLDER] [scene ...]

--old is a commit (HEAD when missing), the other side is the working folder. --set and --old-set change options, written
as in a profile. The card is the one the driver gives to Python. Needs what render_scene.py needs, not OptiFine.
"""
import argparse
import io
import subprocess
import tarfile
import tempfile
from pathlib import Path

import numpy as np

import build_packs
import render_scene
import resolve

ROOT = Path(__file__).resolve().parent.parent


def checkout(ref, folder):
    data = subprocess.run(["git", "archive", ref, "java/shaders"], cwd=ROOT, capture_output=True, check=True).stdout
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        archive.extractall(folder, filter="data")
    return folder / "java/shaders"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("jar")
    parser.add_argument("scenes", nargs="*", default=["noon"])
    parser.add_argument("--old", default="HEAD")
    parser.add_argument("--profile", default="HIGH")
    parser.add_argument("--set", nargs="+", default=[])
    parser.add_argument("--old-set", nargs="+", default=[])
    parser.add_argument("--size", default="1920x1080")
    parser.add_argument("--rounds", type=int, default=6)
    parser.add_argument("--save", type=Path)
    args = parser.parse_intermixed_args()
    render_scene.WIDTH, render_scene.HEIGHT = map(int, args.size.split("x"))
    with tempfile.TemporaryDirectory() as temporary:
        temporary = Path(temporary)
        sides = []
        for label, root, extra in (("old", checkout(args.old, temporary / "source"), args.old_set),
                                   ("new", ROOT / "java/shaders", args.set)):
            words = build_packs.profiles(root)[args.profile] + extra
            shaders = resolve.resolve(root, words, temporary / label)
            sides.append(render_scene.Simulator(shaders, args.jar, sides[0] if sides else None))
            sides[-1].worlds, sides[-1].blocks = sides[0].worlds, sides[0].blocks
        print(f"{sides[0].gl.info['GL_RENDERER']}, {args.size}, {args.profile}, old = {args.old}")
        for scene in args.scenes:
            compare(sides, scene, args)


def compare(sides, scene, args):
    options = render_scene.SCENES[scene]
    render_scene.FRAMES = 24
    pictures = [np.asarray(side.render(*options)).astype(float) for side in sides]  # also warms both up
    if args.save:
        args.save.mkdir(parents=True, exist_ok=True)
        for label, picture in zip(("old", "new"), pictures):
            render_scene.Image.fromarray(picture.astype("u1")).save(args.save / f"{scene}-{args.profile}-{label}.png")
    render_scene.FRAMES = 8
    rounds = [[], []]
    for index in range(args.rounds):
        for side in ((0, 1) if index % 2 else (1, 0)):
            sides[side].times.clear()
            sides[side].render(*options)
            cost = {name: float(np.median(times)) for name, times in sides[side].times.items()}
            cost["whole frame"] = sum(cost.values())
            rounds[side].append(cost)
    gap = np.abs(pictures[0] - pictures[1])
    print(f"\n{scene}: pictures differ by {gap.mean():.3f} of 255 on average, {np.percentile(gap, 99.9):.0f} in the worst thousandth")
    for name in dict.fromkeys([*rounds[0][0], *rounds[1][0]]):
        old, new = (np.array([cost.get(name, 0.0) for cost in side]) for side in rounds)
        change = (new - old) / np.maximum(old, 1e-6) * 100 if old.any() else np.full(len(old), np.nan)
        spread = (np.percentile(change, 75) - np.percentile(change, 25)) / 2
        verdict = "" if not abs(np.median(change)) > max(1.5, 3 * spread) or abs(np.median(new) - np.median(old)) < 0.01 else "  faster" if np.median(change) < 0 else "  SLOWER"
        print(f"  {name:12} {np.median(old):7.3f} -> {np.median(new):7.3f} ms  {np.median(change):+6.1f}% +-{spread:.1f}{verdict}")


if __name__ == "__main__":
    main()
