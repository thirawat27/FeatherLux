"""Consistency checks for the Java pack that need neither the game nor a graphics card.

Run:  python tools/verify_java.py
"""
import json
import re
import tempfile
import zipfile
from pathlib import Path

import build_packs

ROOT = Path(__file__).resolve().parent.parent
SHADERS = ROOT / "java/shaders"
problems = []


def check(ok, text):
    if not ok:
        problems.append(text)


def properties(path):
    lines = path.read_text(encoding="utf-8").splitlines()
    return dict(line.split("=", 1) for line in lines if "=" in line and not line.startswith("#"))


def read_options(settings):
    """name -> (default, allowed values)"""
    found = {}
    for off, name, value, note in re.findall(r"^(//)?#define ([A-Z]\w+)(?: ([\d.]+))? // (.+)$", settings, re.M):
        allowed = re.search(r"\[(.+)\]", note)
        found[name] = (value or ("false" if off else "true"), allowed[1].split() if allowed else ["true", "false"])
    for name, value, note in re.findall(r"^const \w+ (\w+) = ([\d.]+); // .*\[(.+)\]$", settings, re.M):
        found[name] = (value, note.split())
    return found


settings = (SHADERS / "lib/settings.glsl").read_text(encoding="utf-8")
options = read_options(settings)

for name, (default, allowed) in options.items():
    check(default in allowed, f"default of {name} is not in its list")
    if allowed == ["true", "false"]:
        check(re.search(rf"^#ifdef {name}$", settings, re.M), f"{name} has no #ifdef in settings.glsl")

pack = properties(SHADERS / "shaders.properties")
shown = []
for key, value in pack.items():
    if key == "screen" or key.startswith("screen."):
        for word in value.split():
            if word.startswith("["):
                check(f"screen.{word[1:-1]}" in pack, f"screen {word} is missing")
            elif not word.startswith("<"):
                shown.append(word)
check(sorted(shown) == sorted(options), f"menu and options differ: {set(shown) ^ set(options)}")
for word in pack["sliders"].split():
    check(word in options and options[word][1][0] != "true", f"slider {word} is not a number option")

profiles = {k[8:]: v.split() for k, v in pack.items() if k.startswith("profile.")}
check(list(profiles) == ["POTATO", "LOW", "MEDIUM", "HIGH", "ULTRA"], "profile list changed")
names = None
wanted_values = {}
for profile, words in profiles.items():
    values = {}
    for word in words:
        name, _, value = word.partition("=")
        values[name.lstrip("!")] = value or ("false" if word.startswith("!") else "true")
    names = names or list(values)
    wanted_values[profile] = values
    check(list(values) == names, f"profile {profile} sets other options than the first")
    for name, value in values.items():
        check(name in options and value in options[name][1], f"profile {profile}: {name}={value} is not allowed")
        if profile == "HIGH":
            check(options[name][0] == value, f"HIGH differs from the default of {name}")

languages = {p.stem: properties(p) for p in (SHADERS / "lang").glob("*.lang")}
check(set(languages) == {"en_us", "th_th"}, "language files missing")
wanted = {f"option.{n}" for n in options} | {f"option.{n}.comment" for n in options}
wanted |= {k for k in pack if k.startswith(("screen.", "profile."))}
for language, texts in languages.items():
    check(wanted <= set(texts), f"{language} lacks {wanted - set(texts)}")
    check(all(texts.values()), f"{language} has empty texts")
check(set(languages["en_us"]) == set(languages["th_th"]), "the two languages have different keys")

known = json.loads((ROOT / "tools/data/java_blocks.json").read_text(encoding="utf-8"))["since"]
blocks = (SHADERS / "block.properties").read_text(encoding="utf-8")
used = re.findall(r"minecraft:([\w:=,]+)", blocks)
check(len(used) == len(set(used)), "a block is listed twice")
check(all(b.split(":")[0] in known for b in used), "unknown block name")

programs = list(SHADERS.glob("*.?sh")) + list(SHADERS.glob("world*/*.?sh"))
for path in programs:
    text = path.read_text(encoding="utf-8")
    check(text.startswith("#version 330 core\n"), f"{path.name} does not start with #version")
    twin = path.with_suffix(".fsh" if path.suffix == ".vsh" else ".vsh")
    check(twin.exists(), f"{twin.name} is missing")
for path in SHADERS.rglob("*"):
    if path.is_file():
        check(b"\r" not in path.read_bytes() or path.suffix == ".png", f"{path.name} has Windows line ends")
for path in list(SHADERS.glob("lib/*")) + list(SHADERS.glob("program/*")):
    for target in re.findall(r'#include "(.+)"', path.read_text(encoding="utf-8")):
        check((SHADERS / target.lstrip("/")).exists(), f"{path.name} includes missing {target}")

# AMD drivers refuse a function with the name of one that GLSL has built in, here the old noise functions.
for path in list(SHADERS.glob("lib/*")) + list(SHADERS.glob("program/*")):
    clash = re.search(r"(?m)^\s*\w+ (noise[1-4])\(", path.read_text(encoding="utf-8"))
    check(not clash, f"{path.name} defines {clash and clash[1]}, a name GLSL has already")

# Naming the second shadow map makes OptiFine keep and copy it, so only lib/shadow.glsl may, inside its #ifdef.
for path in list(SHADERS.glob("lib/*")) + list(SHADERS.glob("program/*")):
    text = path.read_text(encoding="utf-8")
    if path.name == "shadow.glsl" and path.parent.name == "lib":
        text = re.sub(r"(?s)#ifdef COLORED_SHADOWS\n.*?#(?:else|endif)", "", text)
    check(not re.search(r"(?m)^[^/\n]*\bshadowtex1\b", text), f"{path.name} reads shadowtex1 without COLORED_SHADOWS")

# Each zip starts with its own profile; apart from that they are the same.
with tempfile.TemporaryDirectory() as folder:
    contents = {}
    for name in build_packs.PACKS:
        build_packs.build(Path(folder), name)
        with zipfile.ZipFile(Path(folder) / name) as archive:
            contents[name] = {n: archive.read(n) for n in archive.namelist()}
full = contents[build_packs.NAME]
check(full[build_packs.SETTINGS].decode() == settings, "the main zip does not hold the settings of the source")
for name, files in contents.items():
    start = read_options(files[build_packs.SETTINGS].decode())
    wanted_start = {n: (wanted_values[build_packs.PACKS[name]].get(n, default), allowed) for n, (default, allowed) in options.items()}
    check(start == wanted_start, f"{name} does not start with profile {build_packs.PACKS[name]}")
    check(files.keys() == full.keys(), f"{name} holds other files than the main zip")
    check(all(files[n] == full[n] for n in full if n != build_packs.SETTINGS), f"{name} differs from the main zip in more than its settings")

for text in problems:
    print("PROBLEM", text)
print(f"{len(options)} options, {len(profiles)} profiles, {len(used)} block entries, {len(programs)} program files: "
      + ("all checks passed" if not problems else f"{len(problems)} problems"))
raise SystemExit(bool(problems))
