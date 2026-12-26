"""Compiles and links every program of the Java pack without the game, OptiFine or Iris.

This is what the automatic checks on GitHub run, with Mesa's software renderer. It joins the
include files itself, so it does not replace tools/check_all.py, which uses OptiFine's own loader.

Run:  python tools/check_glsl.py        (needs: pip install moderngl)
"""
import re
import sys
from pathlib import Path

import moderngl

SHADERS = Path(__file__).resolve().parent.parent / "java/shaders"
SETTINGS = (SHADERS / "lib/settings.glsl").read_text(encoding="utf-8")
PROPERTIES = (SHADERS / "shaders.properties").read_text(encoding="utf-8")
PROFILES = {name: words.split() for name, words in re.findall(r"(?m)^profile\.(\w+)=(.+)$", PROPERTIES)}
SWITCHES = re.findall(r"(?m)^(?://)?#define ([A-Z]\w+) //", SETTINGS)
# label: (profile, extra words, MC_VERSION, Iris)
VARIANTS = {
    **{name: (name, [], 12111, False) for name in PROFILES},
    "HIGH as 1.21": ("HIGH", [], 12100, False),
    "HIGH as 26.3": ("HIGH", [], 260300, False),
    **{f"{name} for Iris": (name, [], 260300, True) for name in ("POTATO", "ULTRA")},
    "every switch on": ("HIGH", SWITCHES, 12111, False),
    "every switch off": ("HIGH", ["!" + name for name in SWITCHES], 12111, False),
    "blocky clouds": ("HIGH", ["CLOUDS=3"], 12111, False),
    "no clouds": ("HIGH", ["CLOUDS=0"], 12111, False),
    "test view": ("HIGH", ["DEBUG_VIEW=1"], 12111, False),
}


def settings_with(words):
    text = SETTINGS
    for word in words:
        name, _, value = word.lstrip("!").partition("=")
        if value:
            text, count = re.subn(rf"(?m)^(#define {name} |const \w+ {name} = )[\d.]+", rf"\g<1>{value}", text)
        else:
            text, count = re.subn(rf"(?m)^(?://)?#define {name}\b", ("//" if word[0] == "!" else "") + f"#define {name}", text)
        if count != 1:
            raise SystemExit(f"option {word} was not found in settings.glsl")
    return text


def join(path, settings):
    text = settings if path.name == "settings.glsl" else path.read_text(encoding="utf-8")
    return re.sub(r'(?m)^#include "/(.+)"$', lambda m: join(SHADERS / m[1], settings), text)


def main():
    options = {"backend": "egl"} if sys.platform == "linux" else {}
    context = moderngl.create_context(standalone=True, require=330, **options)
    print(context.info["GL_RENDERER"], "| GL", context.info["GL_VERSION"])
    names = sorted(p.relative_to(SHADERS).with_suffix("") for p in SHADERS.rglob("*.fsh"))
    failed = total = 0
    seen = {}
    for label, (profile, extra, version, iris) in VARIANTS.items():
        settings = settings_with(PROFILES[profile] + extra)
        bad = 0
        for name in names:
            sources = []
            for extension in ("vsh", "fsh"):
                text = join(SHADERS / f"{name.as_posix()}.{extension}", settings)
                text = text.replace("\n", f"\n#define MC_VERSION {version}\n" + ("#define IS_IRIS\n" if iris else ""), 1)
                sources.append(text.replace("in ivec2 vaUV2;", "in uvec2 vaUV2;") if iris else text)
            key = tuple(sources)
            if key not in seen:
                try:
                    program = context.program(vertex_shader=sources[0], fragment_shader=sources[1])
                    # From 1.21.11 on the game never sends this tint for chunks, so it would be 0 and hide the land.
                    seen[key] = not ("#define FL_TERRAIN" in sources[1] and "colorModulator" in program)
                    if not seen[key]:
                        print(f"ERROR {label}: {name.as_posix()} reads colorModulator, which chunks do not get")
                    program.release()
                except moderngl.Error as problem:
                    seen[key] = False
                    print(f"ERROR {label}: {name.as_posix()}\n{str(problem).strip()[:1500]}")
            bad += not seen[key]
        total += len(names)
        failed += bad
        print(f"{'FAIL' if bad else 'ok  '} {label:18} {len(names) - bad}/{len(names)}", flush=True)
    print(f"{total - failed} of {total} programs compiled and linked")
    raise SystemExit(bool(failed))


if __name__ == "__main__":
    main()
