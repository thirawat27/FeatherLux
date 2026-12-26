<h1><img src="docs/assets/logo.svg" alt="FeatherLux" width="560"></h1>

Soft light, airy haze and clear teal water for Minecraft, in one look for both editions.
[Website](https://thirawat27.github.io/FeatherLux/) · [Downloads](https://github.com/thirawat27/FeatherLux/releases) · [Compatibility](docs/COMPATIBILITY.md) · [ภาษาไทย](#ภาษาไทย)

![Pale morning light through cherry trees](docs/showcase/cherry.webp)

| | |
|---|---|
| ![Forest](docs/showcase/forest.webp) | ![Coast](docs/showcase/coast.webp) |
| ![Storm with lightning](docs/showcase/storm.webp) | ![Village in the rain](docs/showcase/village-rain.webp) |
| ![Moon over a lake](docs/showcase/moonlake.webp) | ![Glowing ores](docs/showcase/ores.webp) |
| ![Warped forest](docs/showcase/warped.webp) | ![Black hole in the End](docs/showcase/end.webp) |

These pictures come from the Java pack's own shaders in a small test scene. They are not screenshots of the game, and the Bedrock pack looks different.

## Two packs

| | Java Edition | Bedrock Edition |
|---|---|---|
| File | `FeatherLux-Java.zip` | `FeatherLux-Bedrock.mcpack` |
| Needs | 1.21 or later with OptiFine or Iris | 1.21.120 or later with Vibrant Visuals |
| Sky | Sun, moon, clouds, aurora over icy land, black hole in the End | Own colours for every hour, the Nether and the End |
| Air | Haze, light shafts, valley mist | Volumetric haze and light shafts |
| Water | Waves, reflections, refraction, light patterns | Waves, light patterns, five kinds of water by biome |
| Weather | Blocky drops, rings, puddles, lightning | Thicker storm haze |
| Materials | Glowing ores, optional PBR from resource packs | 190 original block textures with metal, gloss and glow |
| Wind | Leaves, grass, water, clouds and rain share one wind | Not possible in Vibrant Visuals |
| Settings | 51 options, five profiles from Potato to Ultra | None |

The Bedrock pack replaces the look of the blocks it has textures for, because Bedrock only accepts material data together with a picture from the same pack.

## Install

**Java with OptiFine**

1. Install [OptiFine](https://optifine.net/downloads) for your version.
2. From Minecraft 26.2 on, set Options › Video Settings › Graphics API to **Prefer OpenGL** and restart.
3. Open Options › Video Settings › Shaders › Shaders Folder and put `FeatherLux-Java.zip` there. Do not unpack it.
4. Choose FeatherLux, then a profile under Shader Options.

**Java with Iris**: install [Iris](https://www.irisshaders.dev/download) with Sodium, then follow steps 2 to 4 under Options › Video Settings › Shader Packs.

**Bedrock**: open `FeatherLux-Bedrock.mcpack`, activate it under Settings › Global Resources, then choose Vibrant Visuals under Settings › Video.

Too slow? Pick a lower profile first. Then lower the shadow resolution, cloud steps and light shafts.

## ภาษาไทย

แสงนุ่ม หมอกโปร่ง และน้ำสีเขียวอมฟ้าใส โทนเดียวกันทั้ง Java และ Bedrock ภาพด้านบนมาจากเชดเดอร์ของแพ็ก Java ในฉากทดสอบ ไม่ใช่ภาพจากในเกม

**Java กับ OptiFine**

1. ติดตั้ง [OptiFine](https://optifine.net/downloads) ให้ตรงกับรุ่นเกม
2. ตั้งแต่ Minecraft 26.2 ให้ตั้ง Options › Video Settings › Graphics API เป็น **Prefer OpenGL** แล้วเปิดเกมใหม่
3. เปิด Options › Video Settings › Shaders › Shaders Folder แล้ววาง `FeatherLux-Java.zip` ลงไป ไม่ต้องแตกไฟล์
4. เลือก FeatherLux แล้วเลือกโปรไฟล์ใน Shader Options

**Java กับ Iris**: ติดตั้ง [Iris](https://www.irisshaders.dev/download) พร้อม Sodium แล้วทำข้อ 2 ถึง 4 ที่ Options › Video Settings › Shader Packs

**Bedrock**: เปิดไฟล์ `FeatherLux-Bedrock.mcpack` เปิดใช้ที่ Settings › Global Resources แล้วเลือก Vibrant Visuals ที่ Settings › Video ต้องใช้รุ่น 1.21.120 ขึ้นไป

ถ้าเครื่องช้า ให้เลือกโปรไฟล์ที่ต่ำลงก่อน แล้วค่อยลดความละเอียดเงา จำนวนขั้นของเมฆ และลำแสง

## Build

```
python tools/build_packs.py
```

This writes both files to `dist/`. [MAINTENANCE.md](MAINTENANCE.md) explains the tools, the checks and how to release.

## License

[GPL-3.0](LICENSE). All shaders, settings and textures were made for this project. Not an official Minecraft product, and not approved by or associated with Mojang or Microsoft.
