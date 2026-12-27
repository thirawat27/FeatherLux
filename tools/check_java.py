"""Checks the Java pack with the shader loader of an installed OptiFine.

The pack is read by OptiFine's own classes (from your .minecraft folder), then every
program is compiled and linked on the graphics card. Nothing is changed in .minecraft.
Set FL_JAVA to another java.exe to let the driver pick a different card for it.

Run:  python tools/check_java.py 1.21.11-OptiFine_HD_U_J9 OUTPUT_FOLDER [NAME=value | PROFILE=name ...]
"""
import json
import os
import re
import subprocess
import sys
import zipfile
from pathlib import Path

import build_packs

ROOT = Path(__file__).resolve().parent.parent
MINECRAFT = Path(os.environ["APPDATA"]) / ".minecraft"


def library_paths(version):
    """Class path of a launcher version: OptiFine's own classes first, then the game."""
    info = json.loads((MINECRAFT / "versions" / version / f"{version}.json").read_text(encoding="utf-8"))
    parent = info["inheritsFrom"]
    game = json.loads((MINECRAFT / "versions" / parent / f"{parent}.json").read_text(encoding="utf-8"))
    paths = [MINECRAFT / "libraries" / lib["downloads"]["artifact"]["path"]
             for lib in game["libraries"] if "artifact" in lib.get("downloads", {})]
    jar = MINECRAFT / "versions" / parent / f"{parent}.jar"
    return parent, [p for p in paths if p.exists()] + [jar]


def prepare(version, output):
    """Unpacks what the checker needs from one installed version and returns its class path."""
    parent, libraries = library_paths(version)
    edition = version.split("-OptiFine_")[1]
    source = MINECRAFT / "libraries/optifine/OptiFine" / f"{parent}_{edition}" / f"OptiFine-{parent}_{edition}.jar"
    classes = output / "optifine"
    if not (classes / "notch").exists():
        with zipfile.ZipFile(source) as archive:
            archive.extractall(classes, [n for n in archive.namelist() if n.startswith("notch/")])
    # The game jar is signed, OptiFine's replacement classes are not: use an unsigned copy.
    unsigned = output / "game.jar"
    signed_jar = libraries.pop()
    if not unsigned.exists():
        with zipfile.ZipFile(signed_jar) as signed, zipfile.ZipFile(unsigned, "w") as copy:
            for item in signed.infolist():
                if not item.filename.startswith("META-INF/"):
                    copy.writestr(item.filename, signed.read(item))
    libraries.append(unsigned)
    build = output / "build"
    build.mkdir(parents=True, exist_ok=True)
    class_path = os.pathsep.join(str(p) for p in [build, classes / "notch", *libraries])
    subprocess.run(["javac", "-nowarn", "-cp", class_path, "-d", str(build), str(ROOT / "tools/ShaderCheck.java")], check=True)
    return class_path


def startup_classes(jar):
    """Names of the game's version and start-up classes; they differ in every release."""
    names = {b"Game version not set": "", b"Not bootstrapped": ""}
    with zipfile.ZipFile(jar) as archive:
        for entry in archive.namelist():
            if entry.endswith(".class") and (entry.count("/") == 0 or entry.startswith("net/minecraft/")):
                data = archive.read(entry)
                for text in names:
                    if text in data:
                        names[text] = entry[:-6].replace("/", ".")
    return ",".join(names.values())


def expand(changes):
    """Turns PROFILE=NAME into the options of that profile."""
    result = []
    for change in changes:
        if change.startswith("PROFILE="):
            text = (ROOT / "java/shaders/shaders.properties").read_text(encoding="utf-8")
            words = re.search(rf"^profile\.{change[8:]}=(.+)$", text, re.M)[1].split()
            result += [w if "=" in w else w[1:] + "=false" if w[0] == "!" else w + "=true" for w in words]
        else:
            result.append(change)
    return result


def check(class_path, output, changes, game_version="", iris=False, name=build_packs.NAME):
    """Runs the checker once. game_version pretends to be another MC_VERSION, iris imitates that loader, name picks the zip."""
    output.mkdir(parents=True, exist_ok=True)
    build_packs.build(output, name)
    with zipfile.ZipFile(output / name) as archive:
        archive.extractall(output / "pack")
    return subprocess.run(
        [os.environ.get("FL_JAVA", "java"), "-Xms64m", "-Xmx900m", "-XX:+UseSerialGC", "--enable-native-access=ALL-UNNAMED", f"-Dfl.version={game_version}",
         f"-Dfl.startup={'' if changes else startup_classes(class_path.split(os.pathsep)[-1])}",
         f"-Dfl.iris={str(iris).lower()}", f"-Dfl.zip={output / name}",
         "-cp", class_path, "ShaderCheck", str(output / "pack/shaders"), str(output / "shaders"), *expand(changes)],
        cwd=output, capture_output=True, text=True, encoding="utf-8", errors="replace")


def main():
    version, output, *changes = sys.argv[1:]
    output = Path(output).resolve()
    run = check(prepare(version, output), output, changes)
    print(run.stdout + run.stderr)
    raise SystemExit(run.returncode)


if __name__ == "__main__":
    main()
