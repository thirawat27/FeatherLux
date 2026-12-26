"""Checks the Bedrock pack without the game: JSON, links between files, value ranges and pictures.

Run:  python tools/verify_bedrock.py      (needs pillow)
"""
import json
import re
import uuid
from pathlib import Path

from PIL import Image

PACK = Path(__file__).resolve().parent.parent / "bedrock"
problems = []

# Oldest format version that has every field we use, from Microsoft's Vibrant Visuals documentation.
KINDS = {
    "atmospherics": ("1.21.40", "minecraft:atmosphere_settings"), "biomes": ("1.21.120", "minecraft:client_biome"),
    "color_grading": ("1.21.90", "minecraft:color_grading_settings"), "fogs": ("1.21.90", "minecraft:fog_settings"),
    "lighting": ("1.21.80", "minecraft:lighting_settings"), "local_lighting": ("1.21.120", "minecraft:local_light_settings"),
    "pbr": ("1.21.40", "minecraft:pbr_fallback_settings"), "shadows": ("1.21.80", "minecraft:shadow_settings"),
    "water": ("1.21.120", "minecraft:water_settings"),
}
# Every number the pack may hold: path without the settings name -> lowest and highest value.
RANGES = {
    r"directional_lights\.orbital\.(sun|moon)\.illuminance": (0, 110000), r"directional_lights\.orbital\.orbital_offset_degrees": (0, 359.98),
    r"directional_lights\.flash\.illuminance": (0, 110000), r"emissive\.desaturation": (0, 1), r"ambient\.illuminance": (0, 5), r"sky\.intensity": (.1, 1),
    r"horizon_blend_stops\.(min|start|mie_start|max)": (0, 1.2), r"rayleigh_strength": (0, 11), r"sun_mie_strength": (0, 60),
    r"moon_mie_strength": (0, 20), r"sun_glare_shape": (0, 50),
    r"color_grading\.\w+\.contrast": (0, 4), r"color_grading\.\w+\.gain": (0, 10), r"color_grading\.\w+\.gamma": (0, 4),
    r"color_grading\.\w+\.offset": (-1, 1), r"color_grading\.\w+\.saturation": (0, 10), r"color_grading\.shadows\.shadowsMax": (.1, 1),
    r"color_grading\.temperature\.temperature": (1000, 15000),
    r"particle_concentrations\.cdom": (0, 15), r"particle_concentrations\.chlorophyll": (0, 10), r"particle_concentrations\.suspended_sediment": (0, 300),
    r"waves\.depth": (0, 3), r"waves\.direction_increment": (0, 360), r"waves\.frequency": (.01, 3), r"waves\.frequency_scaling": (0, 2), r"waves\.mix": (0, 1),
    r"waves\.octaves": (1, 30), r"waves\.pull": (-1, 1), r"waves\.shape": (1, 10), r"waves\.speed": (.01, 10), r"waves\.speed_scaling": (0, 2),
    r"caustics\.frame_length": (.01, 5), r"caustics\.power": (1, 6), r"caustics\.scale": (.1, 5),
    r"distance\.\w+\.(transition_fog\.init_fog\.)?fog_(start|end)": (0, 512), r"distance\.water\.transition_fog\.(min|mid)_percent": (0, 1),
    r"distance\.water\.transition_fog\.(mid|max)_seconds": (0, 600),
    r"volumetric\.density\.\w+\.max_density": (0, 1), r"volumetric\.density\.\w+\.(max|zero)_density_height": (-64, 320),
    r"volumetric\.media_coefficients\.\w+\.(scattering|absorption)": (0, 1), r"volumetric\.henyey_greenstein_g\.\w+\.henyey_greenstein_g": (-1, 1),
    r".*color": (0, 255), r"\w+\.global_metalness_emissive_roughness_subsurface": (0, 255), r"texel_size": (1, 1024),
}
WORDS = {"operator": {"generic"}, "type": {"color_temperature", "white_balance"}, "shadow_style": {"soft_shadows", "blocky_shadows"},
         "light_type": {"point_light", "static_light"}, "render_distance_type": {"fixed", "render"}}


def check(ok, text):
    if not ok:
        problems.append(text)


def no_twins(pairs):
    check(len({k for k, _ in pairs}) == len(pairs), f"a key is written twice: {[k for k, _ in pairs]}")
    return dict(pairs)


def walk(value, path, where):
    if isinstance(value, dict):
        if value and all(re.fullmatch(r"[\d.]+", k) for k in value):
            times = [float(k) for k in value]
            check(times == sorted(set(times)) and times[0] == 0 and times[-1] == 1, f"{where}: key frames of {path} must run from 0 to 1")
            for v in value.values():
                walk(v, path, where)
        else:
            for k, v in value.items():
                walk(v, f"{path}.{k}" if path else k, where)
    elif isinstance(value, list):
        check(len(value) in (3, 4), f"{where}: {path} has {len(value)} parts")
        for v in value:
            walk(v, path, where)
    elif isinstance(value, bool):
        check(path.endswith((".enabled", ".uniform")), f"{where}: unexpected true/false in {path}")
    elif isinstance(value, str):
        last = path.rsplit(".")[-1]
        check(value in WORDS[last] if last in WORDS else last.endswith("color") and re.fullmatch(r"#[0-9A-Fa-f]{6}", value), f"{where}: {path} = {value}")
    else:
        found = next((r for p, r in RANGES.items() if re.fullmatch(p, path)), None)
        check(found, f"{where}: unknown setting {path}")
        check(not found or found[0] <= value <= found[1], f"{where}: {path} = {value} is out of range")


files = {p.relative_to(PACK).as_posix(): json.loads(p.read_text(encoding="utf-8"), object_pairs_hook=no_twins) for p in PACK.rglob("*.json")}
known, same = {}, {}
for path, data in files.items():
    folder = path.split("/")[0]
    if folder not in KINDS:
        check(path == "manifest.json" or folder in ("textures", "texts"), f"{path}: unexpected file")
        continue
    version, kind = KINDS[folder]
    check(data.get("format_version") == version and set(data) == {"format_version", kind}, f"{path}: wrong format version or root")
    body = dict(data[kind])
    if "description" in body:
        name = body.pop("description")["identifier"]
        check((folder, name) not in known, f"{path}: {name} exists twice")
        known[folder, name] = path
    if folder == "biomes":
        continue
    if folder == "local_lighting":
        check(all(re.fullmatch(r"minecraft:\w+", block) for block in body), f"{path}: bad block name")
        for light in body.values():
            walk(light, "", path)
        continue
    walk(body, "", path)
    # These cannot blend at a biome border, so all files have to agree.
    shared = {"lighting": lambda: body["directional_lights"]["orbital"]["orbital_offset_degrees"], "color_grading": lambda: body["tone_mapping"],
              "water": lambda: (body["caustics"], body["waves"]["enabled"])}
    if folder in shared:
        check(same.setdefault(folder, shared[folder]()) == shared[folder](), f"{path}: a value that cannot blend differs from the other files")

used = set()
biomes = json.loads((PACK.parent / "tools/data/bedrock_biomes.json").read_text(encoding="utf-8"))
for biome in biomes:
    parts = files.get(f"biomes/{biome}.client_biome.json", {}).get("minecraft:client_biome", {}).get("components", {})
    for folder, part, field in (("fogs", "fog_appearance", "fog_identifier"), ("atmospherics", "atmosphere_identifier", "atmosphere_identifier"),
                                ("color_grading", "color_grading_identifier", "color_grading_identifier"),
                                ("lighting", "lighting_identifier", "lighting_identifier"), ("water", "water_identifier", "water_identifier")):
        name = parts.get(f"minecraft:{part}", {}).get(field)
        check((folder, name) in known, f"{biome}: {field} {name} does not exist")
        used.add((folder, name))
    check(set(biomes[biome]) <= set(parts), f"{biome}: lost a component of the game")
for item in known:
    check(item in used or item[0] == "biomes", f"{known[item]} is used by no biome")
check(sum(1 for k in known if k[0] == "biomes") == len(biomes), "there is a biome file without data")
for needed in ("atmospherics/atmospherics.json", "color_grading/color_grading.json", "lighting/global.json", "water/water.json"):
    check(needed in files, f"{needed} is missing: biomes of other packs need it")

manifest = files["manifest.json"]
ids = [manifest["header"]["uuid"], *(m["uuid"] for m in manifest["modules"])]
check(len(set(ids)) == len(ids) and all(uuid.UUID(i).version == 4 for i in ids), "manifest: the UUIDs must be valid and different")
check(manifest["format_version"] == 2 and manifest["header"]["min_engine_version"] == [1, 21, 120], "manifest: wrong version")
check(manifest["capabilities"] == ["pbr"] and [m["type"] for m in manifest["modules"]] == ["resources"], "manifest: must be one resources module with pbr")
for language in files["texts/languages.json"]:
    check("pack.description=" in (PACK / f"texts/{language}.lang").read_text(encoding="utf-8"), f"{language}: no pack.description")
check(Image.open(PACK / "pack_icon.png").size == (256, 256), "pack_icon.png has the wrong size")

pictures, sets = set(), 0
frames = {"sea_lantern": 5, "magma": 3}
for path, data in files.items():
    if not path.endswith(".texture_set.json"):
        check(not path.startswith("textures/"), f"{path}: unexpected file")
        continue
    sets += 1
    layers = data["minecraft:texture_set"]
    folder, name = (PACK / path).parent, Path(path).name.removesuffix(".texture_set.json")
    check(data["format_version"] == "1.21.30" and layers.get("color") == name, f"{path}: wrong version or colour layer")
    check(set(layers) <= {"color", "metalness_emissive_roughness_subsurface", "heightmap"}, f"{path}: unknown layer")
    for layer, mode in (("color", "RGBA"), ("metalness_emissive_roughness_subsurface", "RGBA"), ("heightmap", "L")):
        if layer in layers:
            file = folder / f"{layers[layer]}.png"
            check(file.exists(), f"{path}: {file.name} is missing")
            pictures.add(file)
            if file.exists():
                image = Image.open(file)
                check(image.mode == mode and image.size == (16, 16 * frames.get(name, 1)), f"{file.name}: {image.mode} {image.size}")
for file in (PACK / "textures").rglob("*.png"):
    check(file in pictures, f"{file.name} is used by no texture set")

print("\n".join(problems[:40]))
print(f"{len(files)} JSON files, {len(biomes)} biomes, {sets} texture sets, {len(pictures)} pictures: "
      + (f"{len(problems)} problems" if problems else "all checks passed"))
raise SystemExit(bool(problems))
