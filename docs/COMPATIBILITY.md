# Compatibility

"Loader check" means that OptiFine's own shader loader read the pack and every program compiled and linked. It is not a test inside the game.
**No version is marked as tested in the game yet.**

| Minecraft | OptiFine | Iris | Loader check |
|---|---|---|---|
| 26.4, 26.4.1 | none | 1.12.5 | |
| 26.3 | HD U K3 | 1.12.3 | |
| 26.2 | HD U K2 pre5 | 1.11.4 | |
| 26.1.2 | HD U K1 pre2 | 1.11.4 | |
| 26.1, 26.1.1 | none | 1.11.4 | |
| 1.21.11 | HD U J9 | 1.10.8 | passed |
| 1.21.10 | HD U J7 pre11 | 1.9.7 | |
| 1.21.9 | HD U J7 pre2 | 1.9.7 | |
| 1.21.8 | HD U J6 pre16 | 1.9.6 | passed |
| 1.21.7 | HD U J6 pre7 | 1.9.6 | |
| 1.21.6 | HD U J6 pre3 | 1.9.6 | |
| 1.21.5 | none | 1.8.11 | |
| 1.21.4 | HD U J3 | 1.8.8 | passed with J3 pre5 |
| 1.21.3 | HD U J2 | 1.8.1 | |
| 1.21.2 | none | 1.8.0 | |
| 1.21.1 | HD U J1 | 1.8.14 beta 1 | passed |
| 1.21 | HD U J1 pre9 | 1.8.8 | |

- Either zip serves all versions. Versions without a loader check were compiled with their version number only.
- For Iris only its known differences were imitated; its own loader has not read the pack yet.
- From 26.2 on, set Graphics API to **Prefer OpenGL**. The pack is written for OpenGL. It does not support Vulkan or VulkanMod.
- By day the pack tells a thunderstorm from rain by the colour of the sky, because OptiFine does not report thunder. At night, and in biomes with a grey sky, storm rain starts with the first lightning. Iris reports thunder directly.
- Falling leaves cannot see the ground: they pass through what is below and vanish after about ten blocks.
- Blocks and biomes that the pack does not know get normal light, colour and fog.
- Thunder is the game's own sound, because shader packs cannot play sounds. "Hide Lightning Flashes" also turns off the flash of the pack.

Open OptiFine bugs that a pack cannot fix, last checked on 26 December 2026:

- [8174](https://github.com/sp614x/optifine/issues/8174), reported for 26.2: Terrain looks blurry when a shader pack is turned on after the game started without one. Restart with the pack on.
- [8175](https://github.com/sp614x/optifine/issues/8175), reported for 26.2: Items held by mobs and players are drawn with the wrong shader program.
- [8197](https://github.com/sp614x/optifine/issues/8197): The glowing effect does not show with shaders.
- [8144](https://github.com/sp614x/optifine/issues/8144), reported for 26.1: Render layers set by a pack are ignored.
- [8145](https://github.com/sp614x/optifine/issues/8145), reported for 26.1: Packs are not told about blindness.
- [8146](https://github.com/sp614x/optifine/issues/8146), reported for 26.1: End portals are not recognised by packs.
