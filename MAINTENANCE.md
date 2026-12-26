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
| `python tools/verify_java.py` | | Options, menus, languages, blocks |
| `python tools/check_glsl.py` | moderngl | Compiles all programs in 14 variants without the game, and rejects chunk programs that read a uniform the game does not send them |
| `python tools/check_all.py FOLDER` | installed OptiFine, JDK | Same with OptiFine's own loader, all installed versions |
| `python tools/build_packs.py` | | Writes the zip to `dist/` |

GitHub runs `verify_java.py`, `build_java.py` and `check_glsl.py` on every push to `main` and every pull request. It has no OptiFine, no Iris and no game, so run `check_all.py` and the game tests yourself before a release.

## A new Minecraft version

1. Install its OptiFine and run `check_all.py`. Put any difference in `compat.glsl`, tested with `MC_VERSION`.
2. Add new blocks to `tools/data/java_blocks.json` and run `build_java.py`.
3. Update the lists in `docs/COMPATIBILITY.md` and `VERSIONS` and `GRAPHICS_API` in `docs/assets/site.js`.

## Release

1. Rename "Unreleased" in `CHANGELOG.md` to the number.
2. Run all checks and the game tests below, then commit and push.
3. Push the tag. GitHub checks again, builds the zip and publishes the release; the website follows by itself.

```
git tag v1.0.0
git push origin v1.0.0
```

A tag such as `v1.1.0-beta` becomes a pre-release, and the website keeps offering the last full one.
To take a release back, delete it on GitHub; the website then offers the one before it. Never change the name of the zip.

## Game tests

Test 1.21 and the newest OptiFine version, then the newest Iris. After loading, search `.minecraft/logs/latest.log` for `[Shaders]` with `error`, `invalid` or `warning`; for Iris search for `Iris`.

| Where | Time | Look for |
|---|---|---|
| Shader Options › Test View › Version | any | The right version number |
| Plains and forest | `/time set 0`, `noon`, `12500`, `midnight` | Mist, no black shadows, long shadows, readable night |
| Shore and under water | noon | Teal near land, darker outside, light patterns, no torn reflections |
| Village | `/weather rain`, `/weather thunder` | Calm drops, none under roofs, rings, flash and bolt |
| Snowy plains | midnight | Aurora here, none in a desert |
| Cave with ores | any | Ores glow softly, caves are dark but not black |
| All five Nether biomes, the End | any | Shadows, own colours, black hole |
| Each profile | noon | Loads without an error; note the frame rate |
