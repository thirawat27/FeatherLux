"""Builds the files of a release. The website looks for exactly these names, so never change them.

Both hold the same shaders and every profile. They only differ in the settings a player starts with.

Run:  python tools/build_packs.py [OUTPUT_FOLDER]      (default: dist)
"""
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SETTINGS = "shaders/lib/settings.glsl"
NAME = "FeatherLux-Java.zip"
PACKS = {NAME: "HIGH", "FeatherLux-Java-Lite.zip": "LOW"}  # file: profile it starts with
EXTRA = {ROOT / "LICENSE": "LICENSE.txt", ROOT / "docs/assets/shader.png": "pack.png"}


def profiles(shaders=ROOT / "java/shaders"):
    text = (shaders / "shaders.properties").read_text(encoding="utf-8")
    return {name: words.split() for name, words in re.findall(r"(?m)^profile\.(\w+)=(.+)$", text)}


def settings_with(words, source=ROOT / "java" / SETTINGS):
    """Text of settings.glsl with other defaults. words are written as in a profile: NAME, !NAME or NAME=value."""
    text = source.read_text(encoding="utf-8")
    for word in words:
        name, _, value = word.lstrip("!").partition("=")
        if value:
            text, count = re.subn(rf"(?m)^(#define {name} |const \w+ {name} = )[\d.]+", rf"\g<1>{value}", text)
        else:
            text, count = re.subn(rf"(?m)^(?://)?#define {name}\b", ("//" if word[0] == "!" else "") + f"#define {name}", text)
        if count != 1:
            raise SystemExit(f"option {word} was not found in settings.glsl")
    return text


def build(output, name=NAME):
    output.mkdir(parents=True, exist_ok=True)
    source = ROOT / "java"
    if not (source / "shaders/shaders.properties").exists():
        raise SystemExit("java/shaders/shaders.properties is missing")
    files = [*sorted(p for p in source.rglob("*") if p.is_file()), *EXTRA]
    folders = sorted(p.relative_to(source).as_posix() + "/" for p in source.rglob("*") if p.is_dir())
    with zipfile.ZipFile(output / name, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        # OptiFine only finds the Nether and the End when their folders have entries of their own.
        for folder in folders:
            archive.writestr(zipfile.ZipInfo(folder, (2025, 1, 1, 0, 0, 0)), b"")
        for path in files:
            inside = EXTRA.get(path) or path.relative_to(source).as_posix()
            # A fixed date makes the same source give the same file.
            item = zipfile.ZipInfo(inside, (2025, 1, 1, 0, 0, 0))
            item.compress_type, item.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
            archive.writestr(item, settings_with(profiles()[PACKS[name]]) if inside == SETTINGS else path.read_bytes())
    return len(files)


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "dist")
    for name, profile in PACKS.items():
        print(f"{name}: {build(output, name)} files, {(output / name).stat().st_size / 1024:.0f} KB, starts with {profile}")


if __name__ == "__main__":
    main()
