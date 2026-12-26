"""Renders the pictures of the README and the website with the test scenes of render_scene.py.

These are pictures of the pack's own shaders, but not screenshots of the game: the world is a
small test scene and the game draws more. The texts next to them must say so.

Run:  python tools/build_showcase.py TRANSLATED_SHADERS GAME_JAR [name ...]
      TRANSLATED_SHADERS is the "shaders" folder that tools/check_java.py writes.
      Names that start with "profile-" need a folder that was written with PROFILE=<that profile>.
"""
import json
import sys
from pathlib import Path

import render_scene

OUTPUT = Path(__file__).resolve().parent.parent / "docs" / "showcase"
BAY = {"world": "coast", "eye": (56.0, 15.0, 84.0), "yaw": -42, "up": -7}
# The same view through a whole day, for the time slider of the website.
HOURS = {f"hour-{i}": ("", angle, BAY) for i, angle in enumerate([0.012, 0.060, 0.140, 0.250, 0.400, 0.470, 0.488, 0.545, 0.955])}
PROFILES = {f"profile-{n}": render_scene.SCENES["cherry"] for n in ("potato", "low", "medium", "high", "ultra")}
# The website lets its own drops fall and its own lightning flash, so it needs these views without them.
RAIN, STORM = (render_scene.SCENES[n][2] for n in ("village-rain", "storm"))
LIVE = {"rain-air": (*render_scene.SCENES["village-rain"][:2], {**RAIN, "dry": True}),
        "storm-air": (*render_scene.SCENES["storm"][:2], {**STORM, "dry": True, "calm": True}),
        "storm-flash": (*render_scene.SCENES["storm"][:2], {**STORM, "dry": True})}
PICTURES = ["forest", "canyon", "snow", "ores", "crimson", "warped", "end", "cherry", "coast", "village", "village-rain", "storm", "downpour", "moonlake", "underwater",
            "soul", "endland"]
# Pictures that the website lights and moves; all hours share one relief.
WITH_RELIEF = {"hour-3": "hours", **{n: n for n in PICTURES[:7]}}


def main():
    shaders, jar, *names = sys.argv[1:]
    render_scene.WIDTH, render_scene.HEIGHT = 1600, 900
    scenes = {**{n: render_scene.SCENES[n] for n in PICTURES}, **LIVE, **HOURS, **PROFILES}
    simulator = render_scene.Simulator(shaders, jar)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name in names or [n for n in scenes if n not in PROFILES]:
        path = OUTPUT / f"{name}.webp"
        simulator.render(*scenes[name]).save(path, quality=84, method=6)
        print(f"{path.name:22} {path.stat().st_size // 1024} KB")
        if name in WITH_RELIEF:
            path = OUTPUT / f"{WITH_RELIEF[name]}.relief.webp"
            simulator.relief().save(path, lossless=True, method=6, exact=True)
            # Rows of the camera's rotation: world to view.
            turn = [round(float(v), 5) for v in simulator.camera[0].flatten()]
            path.with_suffix(".json").write_text(json.dumps(turn) + "\n", encoding="utf-8", newline="\n")
            print(f"{path.name:22} {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
