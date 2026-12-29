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
| `python tools/compare_speed.py GAME_JAR SCENES --profile LOW` | moderngl, numpy, pillow | Times the last commit (or `--old COMMIT`) against your working copy in turn, pass by pass, and says how much the pictures differ |
| `tools/resolve.py` | | Not a command: works out the includes and options of a program for one profile, without the game, for `render_scene.py` and `compare_speed.py` |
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

Second round, after 1.0.0. The clock of the card drifts by up to 10%, so old and new were drawn in turn and compared round by round. Percent of the pass, HIGH, simulator with hidden back faces:

| Idea | Pass | Kept |
|---|---|---|
| Water and air in one pass (now `composite1`, shafts moved to `composite`) | both together -12% at noon, -6% at a lake | Yes |
| Land below the clouds does not read the cloud buffer | deferred1 -7% at noon, -13% in a forest | Yes |
| Sky pixels do not read glow and corner shade | deferred1 -7% at noon | Yes |
| Second sky colour only near the edge of the loaded world | air -5% | Yes |
| Bloom blur with five smooth lookups instead of nine | composite4 and 5 -19% | Yes |
| Hand found by its depth instead of two more depth buffers | composite3 -8 to -11% | Yes |
| Lava searched once per picture, in the vertex stage of `final` | final 0.63 → 0.40 where there is none, part of the new hot air | Yes |
| TAA writes one full-size buffer instead of two (`picture.glsl`) | composite3 -2 to -3%, mipmaps -6 to -8%, one write of 16 MB less per frame at 1080p | Yes |
| Corner shade carries its own distance, so the backdrop reads no depth around it (3 MB more) | deferred1 -11% at noon, -18% in a forest | Yes |
| Pixels read straight, without the smooth filter, by TAA and by the backdrop | composite3 -12%, deferred1 -7 to -11% | Yes |
| The same for the pixel in the middle in `water`, `taa` and `backdrop` | -2 to +5% | No, noise |
| Light shafts carry their own distance | composite1 -5% | No, hard edges and bright dots between leaves |
| Shadow lookups stop after three instead of four | terrain -1 to -3% | No, it changes the picture |
| Normals in 10 instead of 16 bits | no change | No, it changes the picture |
| No wind maths for still blocks in the shadow pass, corner shade frame built once | -1 to +2% | No, noise |
| Fewer varyings in the terrain, simpler shadow projection, `textureLod` for shadows, stop when four shadow lookups nearly agree | -5 to +3% | No, noise |
| Early exits in the clouds, closed formula for the mist, other rotation in the half-size pass, cheaper steps of the reflections, reflections skipped where unseen under water, rain sheets skipped near the eye | -4 to +6% | No, noise |
| Glow lookups dropped before reading the normal, whole levels of the glow buffer | deferred -3 to +6% | No, noise |

Whole frame against 1.0.0 with every new sight on: noon -6%, forest -5%, lake -5%, downpour -6%, Nether -4%, the End -10%, ores -10%, LOW -4 to -6%. To time 1.0.0 again, add `composite2` to the passes in `render_scene.py`; it drew the air there. The new sights alone cost 1.5% at noon, 2% at a glowing shore, 5% on a night with fireflies and 11% in the Nether (hot air). Motion blur costs 10% while the view turns.

Third round, after 1.0.1, on a built-in Radeon 780M at 1920x1080 with `compare_speed.py`, as a stand-in for weak machines. There, writing buffers and passing values between stages costs more than arithmetic:

| Idea | Result | Kept |
|---|---|---|
| Terrain writes one buffer instead of three when no pass reads the others (LOW, POTATO) | terrain -9 to -11% | Yes |
| Texture colours made linear with a polynomial instead of `pow` | terrain -3 to -4% | Yes |
| Sky pass leaves land alone without corner shade and glow | deferred1 -12 to -21% in LOW | Yes |
| Flat clouds at full size in the sky pass, half-size pass off | deferred1 -8 to -15%, whole frame another -1.5%, sharper | Yes |
| Glow copies added up at quarter size | final -21 to -38%, whole frame -3% | Yes |
| `final` reads the picture without its small copies | final -8% in the Nether | Yes |
| Rainbow maths only after rain | composite1 -1.5% | Yes |
| Glow tint only where glow arrives | deferred1 -7% | Yes |
| Glow samples that cannot reach dropped before reading their normal | deferred -26 to -34% in the Nether | Yes |
| No blending of empty rain, seed of a rain sheet per corner | weather -3%, then -31% | Yes |
| Tiny plants out of the shadow map beyond 40 blocks | shadow -5 to -7% in a forest | Yes |
| Mirrored rays only where the mirror shows | composite1 -6.5% in the End | Yes |
| Shadow origin once, simpler shadow projection, cloud shadow per vertex | +1 to +2.4% | No |
| Multiplications instead of `pow` in the sky, corner shade frame once, vector mist, early exit for clouds | -1 to +1% | No, noise |
| Cheap mirrored sky | forest -3%, noon +7% | No |
| TAA with five neighbours | composite3 -4% | No, it changes the picture |
| Eight glow samples | deferred -29 to -41% | No, it changes the picture |
| Shafts enlarged with four lookups | composite -2% | No, it changes the picture |
| Fewer octaves for distant water | +9 to +19% | No |
| Wind left out of the vertex stage altogether | terrain -7%, shadow -6% at the very most | No, not the bottleneck; vertex count is |

Whole frame against 1.0.1 with the AMD fix, new sights included:

| Profile | Noon | Forest | Lake | Downpour | Nether |
|---|---|---|---|---|---|
| POTATO | -17% | -5% | -25% | -25% | -5% |
| LOW | -14% | -12% | -14% | -15% | -8% |
| MEDIUM | -5% | -5% | -5% | -8% | -10% |
| HIGH | -4% | -4% | -5% | -8% | -9% |
| ULTRA | -3% | | -3% | | -8% |

POTATO is noisy: up to 4% at noon and in the forest, 6% in the downpour and 9% in the Nether, so its forest and Nether figures prove little. The new lava costs POTATO about 6% of a Nether frame; the sparks cost 0.27 ms where they are on.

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
| Plains after `/weather clear` | `/time set 1000`, back to the sun | Rainbow for about a minute and a half, more mist |
| Meadow with grass | noon, then midnight | Butterflies and seeds, then a few fireflies within about 70 blocks, none farther away from a hill or in flight; none in rain or a desert |
| Warm shore | midnight | Blue lights along the edge of the water |
| Oak forest | `/time add 192000` (one season), four times | Leaves turn autumn, winter, spring, summer; spruce and cherry stay |
| Lava lake, Nether | any | The view above lava shimmers, a held item does not; the lava rolls slowly without seams between blocks and shows the square pixels of the game's texture |
| Each Nether biome | any | Sparks, spores, souls or ash of that biome, none in front of walls that are nearer |
| Clear night, sky in view | several nights | A shooting star now and then, many on rare nights |
| Behind a waterfall | any | No moving slits between the blocks |
| Each profile | noon | Loads without an error; note the frame rate |
