# Maintenance

## Where things are

| Path | What it is | Edit by hand? |
|---|---|---|
| `palette/palette.json` | Colours of the pack | Yes, then run `build_java.py` and `build_logo.py` |
| `java/shaders/lib`, `java/shaders/program` | The shaders | Yes |
| `java/shaders/*.fsh`, `*.vsh`, `world-1`, `world1`, `lib/palette.glsl` | Written by `build_java.py` | No |
| `java/shaders/lib/compat.glsl` | Every difference between versions and loaders | Yes, and only here |
| `docs/` | The website | Yes; `showcase` comes from `build_showcase.py` |

## Tools

| Command | Needs | What it does |
|---|---|---|
| `python tools/build_java.py` | | Writes the program files, blocks and palette |
| `python tools/build_logo.py` | numpy, pillow | Draws the logos of the website and the pack |
| `python tools/verify_java.py` | | Options, menus, languages, blocks, contents of both zips |
| `python tools/check_glsl.py` | moderngl | Compiles all programs in 14 variants without the game, and rejects chunk programs that read a uniform the game does not send them |
| `python tools/check_all.py FOLDER` | installed OptiFine, JDK | Same with OptiFine's own loader, all installed versions |
| `python tools/build_packs.py` | | Writes both zips to `dist/`. `PACKS` in it names the profile each one starts with |

GitHub runs `verify_java.py`, `build_java.py` and `check_glsl.py` on every push to `main` and every pull request. It has no OptiFine, no Iris and no game, so run `check_all.py` and the game tests yourself before a release.

## A new Minecraft version

1. Install its OptiFine and run `check_all.py`. Put any difference in `compat.glsl`, tested with `MC_VERSION`.
2. Add new blocks to `tools/data/java_blocks.json` and run `build_java.py`.
3. Update the lists in `docs/COMPATIBILITY.md` and `VERSIONS` and `GRAPHICS_API` in `docs/assets/site.js`.

## Release

1. Rename "Unreleased" in `CHANGELOG.md` to the number.
2. Run all checks and the game tests below, then commit and push.
3. Push the tag. GitHub checks again, builds both zips and publishes the release; the website follows by itself.

```
git tag v1.0.0
git push origin v1.0.0
```

A tag such as `v1.1.0-beta` becomes a pre-release, and the website keeps offering the last full one.
To take a release back, delete it on GitHub; the website then offers the one before it. Never change the names of the zips.

## Speed

`render_scene.py` prints the time of every pass. Measure before and after on the same card, one change at a time, and keep only what is faster than the noise (about 3%). Tried on an RTX 4050 at 1920x1080, profile HIGH; a whole frame of the test scene takes 3 to 5 ms:

| Idea | Pass, ms before → after | Kept |
|---|---|---|
| One lookup per bloom copy instead of four | final 0.35 → 0.13 | Yes |
| Light of the moment once per pass (`screenlight.glsl`) | composite2 0.29 → 0.21 | Yes |
| Reflections search only where the ray goes behind something | composite under water 1.00 → 0.66 | Yes |
| Mirrored sky only where the mirror shows no land | composite at a lake 0.60 → 0.49 | Yes |
| No glow lookups where nothing glows | deferred 0.37 → 0.32 | Yes |
| No shadow lookups without sky light | terrain in a mine 0.81 → 0.65 | Yes |
| No stars, sun or moon in full rain | deferred1 0.29 → 0.24 | Yes |
| No small copies of the glow buffer when COLORED_GLOW is off | mipmaps in POTATO about 0.13 → none, not re-measured | Yes |
| Water and glass stay out of the shadow map unless COLORED_SHADOWS is on | only shows in the game | Yes |
| Shadow lookups stop after four when those agree | terrain in a forest 2.70 → 2.55 | Yes |
| Light shafts skip clouds and mist where the shadow map is dark | composite1 0.18 → 0.13 | Yes |
| Moving edges found from four corners instead of eight neighbours | composite3 0.36 → 0.33 | Yes |
| No second shadow map unless COLORED_SHADOWS is on | a copy of about 0.06 and 17 MB at 2048, 38 MB at 3072 | Yes |
| No light or cloud shadow worked out per vertex | 0.71 ns per vertex either way | No, not the bottleneck |
| Simpler wind, corner shade and shaft maths, `discard` for empty rain, no light maths per vertex | no change | No |
| Skip faint reflections on polished blocks | composite in the End 0.64 → 0.57 | No, small gain and it changes the picture |
| `gbuffers_terrain_solid` without `discard` | not tried | No, OptiFine does not use that program |

## Game tests

Test 1.21 and the newest OptiFine version, then the newest Iris. After loading, search `.minecraft/logs/latest.log` for `[Shaders]` with `error`, `invalid` or `warning`; for Iris search for `Iris`.

| Where | Time | Look for |
|---|---|---|
| Shader Options › Test View › Version | any | The right version number |
| Plains and forest | `/time set 0`, `noon`, `12500`, `midnight` | Mist, no black shadows, long shadows, readable night, round sun, a few falling leaves per tree |
| Shore and under water | noon | Teal near land, darker outside, light patterns, no torn reflections |
| Village | `/weather rain`, `/weather thunder` | Light, thin drops in rain; long, slanting, dense ones in thunder before any lightning. None under roofs, rings, flash and bolt |
| Snowy plains | midnight | Aurora here, none in a desert |
| Cave with ores | any | Ores glow softly, caves are dark but not black |
| All five Nether biomes, the End | any | Shadows, own colours, black hole with a turning ring |
| Each profile | noon | Loads without an error; note the frame rate |
