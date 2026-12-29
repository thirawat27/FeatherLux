"""Writes the shaders the way a loader hands them to the card: includes joined, options applied, unused parts removed.

It needs neither the game nor OptiFine, so speed can be measured anywhere. tools/check_all.py uses the real loader.
"""
import re
import shutil
from pathlib import Path

import build_packs


def holds(expression, macros):
    """Value of the condition of an #if line."""
    text = re.sub(r"\bdefined\s*(?:\(\s*(\w+)\s*\)|(\w+))", lambda m: str(int((m[1] or m[2]) in macros)), expression.split("//")[0])
    for _ in range(8):
        text = re.sub(r"\b[A-Za-z_]\w*\b", lambda m: macros.get(m[0], "0") or "0", text)
    text = re.sub(r"!(?!=)", " not ", text.replace("&&", " and ").replace("||", " or "))
    return bool(eval(text, {"__builtins__": {}}))


def preprocess(text, macros):
    """Leaves out the lines behind conditions that do not hold. macros is filled on the way."""
    out, stack = [], []  # one [holds now, held before] per open condition
    for line in text.split("\n"):
        word = re.match(r"\s*#\s*(\w+)\s*(.*)", line)
        kind, rest = word.groups() if word else ("", "")
        outer = all(now for now, _ in stack[:-1])
        if kind in ("ifdef", "ifndef", "if"):
            on = False
            if all(now for now, _ in stack):
                on = holds(rest, macros) if kind == "if" else (rest.split()[0] in macros) == (kind == "ifdef")
            stack.append([on, on])
        elif kind == "elif":
            on = outer and not stack[-1][1] and holds(rest, macros)
            stack[-1] = [on, on or stack[-1][1]]
        elif kind == "else":
            stack[-1] = [outer and not stack[-1][1], True]
        elif kind == "endif":
            stack.pop()
        elif all(now for now, _ in stack):
            if kind == "define" and "(" not in rest.split("//")[0].split(" ")[0]:
                name, _, value = rest.split("//")[0].strip().partition(" ")
                macros[name] = value.strip()
            out.append(line)
    return "\n".join(out)


def join(root, path, settings):
    text = settings if path.name == "settings.glsl" else path.read_text(encoding="utf-8")
    return re.sub(r'(?m)^#include "/(.+)"$', lambda m: join(root, root / m[1], settings), text)


def resolve(root, words, output, version=12111):
    """root = a java/shaders folder, words = options written as in a profile. Files get the names of ShaderCheck."""
    shutil.rmtree(output, ignore_errors=True)
    output.mkdir(parents=True)
    settings = build_packs.settings_with(words, root / "lib/settings.glsl")
    options = {}
    preprocess(settings, options)
    properties = preprocess((root / "shaders.properties").read_text(encoding="utf-8"), dict(options, MC_VERSION=str(version)))
    (output / "shaders.properties").write_text(properties, encoding="utf-8")
    wanted = dict(re.findall(r"(?m)^program\.(\S+)\.enabled=(.+)$", properties))
    for path in root.rglob("*.?sh"):
        name = path.relative_to(root).with_suffix("").as_posix()
        if name in wanted and not holds(re.sub(r"\b([A-Z]\w+)\b", r"defined \1", wanted[name]), options):
            continue
        text = join(root, path, settings).replace("\n", f"\n#define MC_VERSION {version}\n", 1)
        (output / path.relative_to(root).as_posix().replace("/", "_")).write_text(preprocess(text, {}), encoding="utf-8", newline="\n")
    return output
