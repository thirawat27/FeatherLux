<div align="center">

<img src="docs/assets/shader.png" alt="" width="128">

# FeatherLux

Soft light, airy haze and clear teal water for Minecraft Java 1.21 or later, with OptiFine or Iris.

[Website](https://thirawat27.github.io/FeatherLux/) · [Downloads](https://github.com/thirawat27/FeatherLux/releases) · [Compatibility](docs/COMPATIBILITY.md) · [ภาษาไทย](#ภาษาไทย)

![Pale morning light through cherry trees](docs/showcase/cherry.webp)

| | |
|---|---|
| ![Forest](docs/showcase/forest.webp) | ![Coast](docs/showcase/coast.webp) |
| ![Storm with lightning](docs/showcase/storm.webp) | ![Village in the rain](docs/showcase/village-rain.webp) |
| ![Moon over a lake](docs/showcase/moonlake.webp) | ![Glowing ores](docs/showcase/ores.webp) |
| ![Warped forest](docs/showcase/warped.webp) | ![Black hole in the End](docs/showcase/end.webp) |

</div>

These pictures come from the pack's own shaders in a small test scene. They are not screenshots of the game.

## What it does

| | |
|---|---|
| Needs | Minecraft 1.21 or later with OptiFine or Iris |
| Sky | Sun, moon, clouds, aurora over icy land, black hole in the End |
| Air | Haze, light shafts, valley mist |
| Water | Waves, reflections, refraction, light patterns |
| Weather | Blocky drops, rings, puddles, lightning |
| Materials | Glowing ores, optional PBR from resource packs |
| Wind | Leaves, grass, water, clouds and rain share one wind |
| Settings | 51 options, five profiles from Potato to Ultra |

## Install

**OptiFine**

1. Install [OptiFine](https://optifine.net/downloads) for your version.
2. From Minecraft 26.2 on, set Options › Video Settings › Graphics API to **Prefer OpenGL** and restart.
3. Open Options › Video Settings › Shaders › Shaders Folder and put `FeatherLux-Java.zip` there. Do not unpack it.
4. Choose FeatherLux, then a profile under Shader Options.

**Iris**: install [Iris](https://www.irisshaders.dev/download) with Sodium, then follow steps 2 to 4 under Options › Video Settings › Shader Packs.

Too slow? Pick a lower profile first. Then lower the shadow resolution, cloud steps and light shafts.

## ภาษาไทย

แสงนุ่ม หมอกโปร่ง และน้ำสีเขียวอมฟ้าใส สำหรับ Minecraft Java Edition ภาพด้านบนมาจากเชดเดอร์ของแพ็กในฉากทดสอบ ไม่ใช่ภาพจากในเกม

**OptiFine**

1. ติดตั้ง [OptiFine](https://optifine.net/downloads) ให้ตรงกับรุ่นเกม
2. ตั้งแต่ Minecraft 26.2 ให้ตั้ง Options › Video Settings › Graphics API เป็น **Prefer OpenGL** แล้วเปิดเกมใหม่
3. เปิด Options › Video Settings › Shaders › Shaders Folder แล้ววาง `FeatherLux-Java.zip` ลงไป ไม่ต้องแตกไฟล์
4. เลือก FeatherLux แล้วเลือกโปรไฟล์ใน Shader Options

**Iris**: ติดตั้ง [Iris](https://www.irisshaders.dev/download) พร้อม Sodium แล้วทำข้อ 2 ถึง 4 ที่ Options › Video Settings › Shader Packs

ถ้าเครื่องช้า ให้เลือกโปรไฟล์ที่ต่ำลงก่อน แล้วค่อยลดความละเอียดเงา จำนวนขั้นของเมฆ และลำแสง

## Build

```
python tools/build_packs.py
```

This writes `FeatherLux-Java.zip` to `dist/`. [MAINTENANCE.md](MAINTENANCE.md) explains the tools, the checks and how to release.

## License

[GPL-3.0](LICENSE). All shaders, settings and textures were made for this project. Not an official Minecraft product, and not approved by or associated with Mojang or Microsoft.
