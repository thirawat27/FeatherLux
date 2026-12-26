"""Builds the Bedrock pack (bedrock/) from the shared palette. Its textures come from tools/build_textures.py.

Only documented Vibrant Visuals files are written, each with the oldest format version that has its
fields. A setting has to be named by every biome, because the game's own biome settings win over the
global files; tools/data/bedrock_biomes.json holds what each biome of 1.21.120 has besides them.

Run:  python tools/build_bedrock.py && python tools/build_textures.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "bedrock"
VERSION = [1, 0, 0]
P = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5))
     for k, v in json.loads((ROOT / "palette/palette.json").read_text(encoding="utf-8")).items()}
BIOMES = json.loads((ROOT / "tools/data/bedrock_biomes.json").read_text(encoding="utf-8"))
WHITE, BLACK = (255, 255, 255), (0, 0, 0)

NETHER = {"hell": "NETHER_SMOKE", "crimson_forest": "NETHER_CRIMSON", "warped_forest": "NETHER_WARPED",
          "soulsand_valley": "NETHER_SOUL", "basalt_deltas": "NETHER_ASH"}
# Overworld moods: (tint of sun and sky, share of it, haze density, saturation, white balance in kelvin)
MOODS = {
    "default": (WHITE, 0.0, 0.050, 1.08, 6500),
    "cold": (P["MOON"], 0.16, 0.060, 1.00, 7200),
    "dry": (P["SUN_DAWN"], 0.18, 0.030, 1.08, 6000),
    "humid": (P["WATER_SHORE"], 0.10, 0.085, 1.12, 6500),
    "pale": (P["CLOUD_SHADE"], 0.30, 0.110, 0.80, 6900),
}
# Water: (CDOM, chlorophyll, sediment, wave depth, fog colour under water)
WATERS = {
    "default": (0.35, 0.45, 0.4, 0.55, P["UNDERWATER_FOG"]),
    "ocean": (0.05, 0.30, 0.0, 0.90, P["UNDERWATER_FOG"]),
    "warm": (0.0, 0.18, 0.0, 0.60, P["WATER_SHORE"]),
    "cold": (0.10, 0.12, 0.0, 0.70, P["WATER_DEEP"]),
    "swamp": (4.0, 2.2, 6.0, 0.25, (74, 104, 72)),
}


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def keys(table):
    """Key frames: 0 noon, 0.25 sunset, 0.5 midnight, 0.75 sunrise, 1 noon again."""
    table = {**table, 1.0: table.get(1.0, table[0.0])}
    return {f"{time:.3f}": list(v) if isinstance(v, tuple) else v for time, v in sorted(table.items())}


def write(path, version, kind, body, name=None):
    if name:
        body = {"description": {"identifier": name}, **body}
    path = PACK / path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"format_version": version, kind: body}, indent=2) + "\n", encoding="utf-8", newline="\n")


def mood_of(biome):
    if biome in ("snowy_slopes", "jagged_peaks", "grove") or any(w in biome for w in ("ice_", "frozen", "cold")):
        return "cold"
    if biome.startswith(("desert", "mesa", "savanna")):
        return "dry"
    if biome == "pale_garden":
        return "pale"
    if any(w in biome for w in ("jungle", "swamp", "lush", "roofed")):
        return "humid"
    return "default"


def water_of(biome):
    for word, water in (("swamp", "swamp"), ("frozen", "cold"), ("cold", "cold"), ("ice", "cold"),
                        ("warm", "warm"), ("ocean", "ocean"), ("beach", "ocean")):
        if word in biome:
            return water
    return "default"


def lighting(name, sun, moon, ambient, power):
    write(f"lighting/{'global' if name == 'default' else name}.json", "1.21.80", "minecraft:lighting_settings", {
        "directional_lights": {
            # The offset cannot blend between biomes, so it is the same everywhere.
            "orbital": {"sun": sun, "moon": moon, "orbital_offset_degrees": 30.0},
            "flash": {"illuminance": 6.0, "color": list(mix(P["END_VIOLET"], WHITE, 0.35))},
        },
        "emissive": {"desaturation": 0.05},
        "ambient": {"illuminance": power, "color": list(ambient)},
        "sky": {"intensity": 1.0},
    }, f"featherlux:{name}_lighting")


def atmosphere(name, zenith, horizon, rayleigh, sun_mie=0.0, moon_mie=0.0, glare=0.0, stops=None):
    write(f"atmospherics/{'atmospherics' if name == 'default' else name}.json", "1.21.40", "minecraft:atmosphere_settings", {
        "horizon_blend_stops": stops or {"min": 0.0, "start": 0.8, "mie_start": 0.5, "max": 1.0},
        "rayleigh_strength": rayleigh, "sun_mie_strength": sun_mie, "moon_mie_strength": moon_mie,
        "sun_glare_shape": glare, "sky_zenith_color": zenith, "sky_horizon_color": horizon,
    }, f"featherlux:{name}_atmospherics")


def grading(name, saturation, kelvin, shadow, contrast=1.08):
    """Shadows get a little colour and light instead of being crushed to black."""
    lift = [round(c / 255 * 0.012, 4) for c in shadow]
    write(f"color_grading/{'color_grading' if name == 'default' else name}.json", "1.21.90", "minecraft:color_grading_settings", {
        "color_grading": {
            "midtones": {"contrast": [contrast] * 3, "gain": [1.0] * 3, "gamma": [2.2] * 3,
                         "offset": [0.0] * 3, "saturation": [saturation] * 3},
            "shadows": {"enabled": True, "shadowsMax": 0.18, "contrast": [contrast * 0.96] * 3, "gain": [1.0] * 3,
                        "gamma": [2.2] * 3, "offset": lift, "saturation": [saturation] * 3},
            "temperature": {"enabled": True, "temperature": kelvin, "type": "color_temperature"},
        },
        "tone_mapping": {"operator": "generic"},
    }, f"featherlux:{name}_color_grading")


def fog(name, water, scatter, density, air=None, glow=0.72, heights=None):
    """Water fog plus a thin volume of air; the volume also carries the light shafts."""
    colour = "#%02X%02X%02X" % water
    reach = 15.0 if air else 60.0
    distance = {"water": {
        "fog_start": 0.0, "fog_end": reach, "fog_color": colour, "render_distance_type": "fixed",
        "transition_fog": {
            "init_fog": {"fog_start": 0.0, "fog_end": 0.01, "fog_color": colour, "render_distance_type": "fixed"},
            "min_percent": 0.25, "mid_seconds": 5, "mid_percent": 0.6, "max_seconds": 30}}}
    if air:
        distance["air"] = air
        distance["weather"] = air
    else:
        distance["weather"] = {"fog_start": 0.12, "fog_end": 0.75, "fog_color": "#6F7B85", "render_distance_type": "render"}
    volume = {"max_density": density, "uniform": True} if not heights else {
        "max_density": density, "max_density_height": heights[0], "zero_density_height": heights[1]}
    densities = {"air": volume, "water": {"max_density": 0.22, "uniform": True}}
    if not air:
        densities["weather"] = {**volume, "max_density": round(density * 2.6, 3)}
    write(f"fogs/{name}.json", "1.21.90", "minecraft:fog_settings", {
        "distance": distance,
        "volumetric": {
            "density": densities,
            "media_coefficients": {
                "air": {"scattering": [round(c / 255 * 0.045, 4) for c in scatter], "absorption": [0.0, 0.0, 0.0]},
                "water": {"scattering": [0.012, 0.024, 0.027], "absorption": [0.20, 0.075, 0.08]}},
            "henyey_greenstein_g": {"air": {"henyey_greenstein_g": glow}, "water": {"henyey_greenstein_g": 0.6}},
        }}, f"featherlux:fog_{name}")


def overworld():
    for name, (tint, share, density, saturation, kelvin) in MOODS.items():
        def t(colour, amount=1.0):
            return mix(colour, tint, share * amount)
        noon, dusk, dawn = P["SUN_NOON"], P["SUN_DUSK"], P["SUN_DAWN"]
        lighting(name,
                 {"illuminance": keys({0: 100.0, .08: 94.0, .17: 60.0, .23: 24.0, .262: 7.0, .283: 1.0, .2915: 0.01, .292: 0.0,
                                       .708: 0.0, .7085: 0.01, .717: 1.0, .738: 7.0, .77: 24.0, .83: 60.0, .92: 94.0}),
                  "color": keys({0: t(noon), .12: t(noon), .19: t(mix(noon, dusk, .45)), .245: t(dusk, .5), .29: t(mix(dusk, P["SKY_VIOLET"], .35), .5),
                                 .5: P["SKY_VIOLET"], .71: t(mix(dawn, P["SKY_CORAL"], .55), .5), .76: t(dawn, .5), .82: t(mix(dawn, noon, .55)), .88: t(noon)})},
                 {"illuminance": keys({0: 0.0, .2: 0.0, .235: 0.35, .3: 0.85, .5: 0.95, .7: 0.85, .73: 0.35, .76: 0.0}),
                  "color": keys({0: P["MOON"]})},
                 mix(P["NIGHT_AMBIENT"], P["SHADOW_NOON"], .5), 0.035)
        night, deep = P["NIGHT_ZENITH"], mix(P["NIGHT_ZENITH"], P["NIGHT_AMBIENT"], .7)
        zenith, horizon = P["SKY_ZENITH_DAY"], P["SKY_HORIZON_DAY"]
        coral, violet, mist = P["SKY_CORAL"], P["SKY_VIOLET"], P["MIST_DAWN"]
        atmosphere(name,
                   keys({0: t(zenith), .17: t(zenith), .22: t(mix(zenith, violet, .35)), .262: t(mix(zenith, violet, .75)), .3: mix(violet, night, .65),
                         .345: night, .655: night, .7: mix(violet, night, .6), .738: t(mix(zenith, violet, .5)), .79: t(mix(zenith, mist, .18)), .84: t(zenith)}),
                   keys({0: t(horizon), .17: t(horizon), .213: t(mix(horizon, P["SUN_DAWN"], .7)), .245: t(coral, .4), .275: t(mix(coral, violet, .6), .4),
                         .32: mix(violet, deep, .7), .36: deep, .64: deep, .69: mix(violet, deep, .55), .722: t(mix(coral, violet, .4), .4),
                         .75: t(mix(P["SUN_DAWN"], coral, .35), .4), .79: t(mix(mist, P["SUN_DAWN"], .35)), .84: t(horizon)}),
                   keys({0: 9.0, .15: 9.0, .25: 5.0, .35: 5.0, .65: 5.0, .75: 5.0, .87: 9.0}),
                   keys({0: 0.0, .16: 0.05, .22: 0.55, .25: 0.95, .29: 0.4, .33: 0.0, .67: 0.0, .71: 0.4, .75: 0.9, .79: 0.5, .85: 0.05}),
                   keys({0: 0.0, .27: 0.0, .34: 0.12, .5: 0.16, .66: 0.12, .73: 0.0}),
                   keys({0: 0.0, .18: 0.02, .25: 0.08, .33: 0.0, .67: 0.0, .75: 0.07, .82: 0.02}),
                   {"min": 0.0, "max": 0.25,
                    "start": keys({0: 0.8, .17: 0.7, .25: 0.5, .31: 0.35, .69: 0.35, .75: 0.4, .83: 0.7}),
                    "mie_start": keys({0: 0.5, .1: 0.5, .2: 1.0, .8: 1.0, .9: 0.5})})
        grading(name, saturation, kelvin, P["SHADOW_NOON"])
        for water in sorted({water_of(b) for b in BIOMES if b not in NETHER and b != "the_end" and mood_of(b) == name}):
            under = WATERS[water][-1]
            fog(f"{name}_{water}", under, t(mix(P["CLOUD_LIT"], P["SKY_HORIZON_DAY"], .5)), density, heights=(66.0, 150.0))


def other_worlds():
    always = {"illuminance": keys({0: 100.0})}
    for biome, key in NETHER.items():
        name = "nether" if biome == "hell" else biome
        colour, smoke = P[key], mix(P[key], BLACK, .68)
        lighting(name, *[{**always, "color": keys({0: mix(colour, P["BLOCK_AMBER"], .4)})}] * 2, mix(colour, P["BLOCK_AMBER"], .35), 0.55)
        atmosphere(name, list(mix(smoke, BLACK, .25)), list(smoke), 0.15)
        fog(name, mix(colour, BLACK, .45), mix(colour, WHITE, .15), 0.10, glow=0.35, air={
            "fog_start": 10.0, "fog_end": 128.0, "fog_color": "#%02X%02X%02X" % smoke, "render_distance_type": "fixed"})
    grading("nether", 1.08, 6200, P["NETHER_SMOKE"])
    light = {**always, "color": keys({0: mix(P["END_HAZE"], P["END_VIOLET"], .35)})}
    lighting("end", light, light, mix(P["END_INDIGO"], P["END_HAZE"], .45), 0.2)
    atmosphere("end", list(mix(P["END_INDIGO"], BLACK, .45)), list(mix(P["END_HAZE"], P["END_INDIGO"], .72)), 11.0,
               stops={"min": 0.0, "start": 1.0, "mie_start": 0.5, "max": 0.25})
    grading("end", 1.0, 6800, P["END_INDIGO"])
    fog("end", P["END_VIOLET"], P["END_HAZE"], 0.14, glow=0.6, air={
        "fog_start": 0.75, "fog_end": 1.0, "fog_color": "#%02X%02X%02X" % mix(P["END_INDIGO"], BLACK, .5), "render_distance_type": "render"})


def water():
    for name, (cdom, chlorophyll, sediment, depth, _) in WATERS.items():
        write(f"water/{'water' if name == 'default' else name}.json", "1.21.120", "minecraft:water_settings", {
            "particle_concentrations": {"cdom": cdom, "chlorophyll": chlorophyll, "suspended_sediment": sediment},
            # Wave on/off and caustics cannot blend between biomes, so they are the same everywhere.
            "waves": {"enabled": True, "depth": depth, "direction_increment": 38.0, "frequency": 0.55, "frequency_scaling": 1.18,
                      "mix": 0.24, "octaves": 16, "pull": 0.3, "shape": 1.6, "speed": 1.4, "speed_scaling": 1.05},
            "caustics": {"enabled": True, "frame_length": 0.08, "power": 2, "scale": 0.6},
        }, f"featherlux:{name}_water")


def biomes():
    for biome, own in BIOMES.items():
        if biome in NETHER or biome == "the_end":
            look = {"hell": "nether", "the_end": "end"}.get(biome, biome)
            grade, haze, sea = "end" if look == "end" else "nether", look, "default"
        else:
            look = grade = mood_of(biome)
            sea = water_of(biome)
            haze = f"{look}_{sea}"
            tone = {"swamp": (86, 122, 92), "cold": mix(P["WATER_SHORE"], P["WATER_DEEP"], .45)}.get(sea, P["WATER_SHORE"])
            own = {**own, "minecraft:water_appearance": {**own["minecraft:water_appearance"], "surface_color": "#%02X%02X%02X" % tone}}
        parts = {**own, "minecraft:fog_appearance": {"fog_identifier": f"featherlux:fog_{haze}"}}
        for kind, value in (("atmosphere", f"{look}_atmospherics"), ("color_grading", f"{grade}_color_grading"),
                            ("lighting", f"{look}_lighting"), ("water", f"{sea}_water")):
            parts[f"minecraft:{kind}_identifier"] = {f"{kind}_identifier": f"featherlux:{value}"}
        write(f"biomes/{biome}.client_biome.json", "1.21.120", "minecraft:client_biome", {"components": parts}, f"minecraft:{biome}")


def shared():
    amber, soul = "#FFB45E", "#6FD6DC"
    lights = {**dict.fromkeys(("torch", "lantern", "candle"), amber), "soul_torch": soul, "soul_lantern": soul,
              "redstone_torch": "#FF6A48", "end_rod": "#F3E9FF", "sea_pickle": "#BFF0DC", "copper_torch": "#A9E3B0", "copper_lantern": "#A9E3B0"}
    write("local_lighting/local_lighting.json", "1.21.120", "minecraft:local_light_settings",
          {f"minecraft:{k}": {"light_color": v, "light_type": "point_light"} for k, v in lights.items()})
    # Soft edges keep the feather look; the texel size matches our 16-pixel textures.
    write("shadows/global.json", "1.21.80", "minecraft:shadow_settings", {"shadow_style": "soft_shadows", "texel_size": 16})
    matte = {"global_metalness_emissive_roughness_subsurface": [0, 0, 220, 0]}
    write("pbr/global.json", "1.21.40", "minecraft:pbr_fallback_settings",
          {"blocks": matte, "actors": {"global_metalness_emissive_roughness_subsurface": [0, 0, 200, 40]}, "particles": matte, "items": matte})
    manifest = {
        "format_version": 2,
        "header": {"name": "FeatherLux", "description": "pack.description", "uuid": "eea3c16d-6c35-43a7-8f50-1ee2784ee99a",
                   "version": VERSION, "min_engine_version": [1, 21, 120]},
        "modules": [{"type": "resources", "uuid": "4e1a1aad-8dc7-434a-888e-d7f5558ef363", "version": VERSION}],
        "capabilities": ["pbr"],
        "metadata": {"license": "GPL-3.0", "url": "https://github.com/thirawat27/FeatherLux"},
    }
    (PACK / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n")
    texts = PACK / "texts"
    texts.mkdir(exist_ok=True)
    (texts / "languages.json").write_text('["en_US"]\n', encoding="utf-8", newline="\n")
    (texts / "en_US.lang").write_text("pack.description=Feather-soft light, airy haze and clear teal water. Turn on Vibrant Visuals.\n",
                                      encoding="utf-8", newline="\n")


if __name__ == "__main__":
    for folder in ("atmospherics", "biomes", "color_grading", "fogs", "lighting", "water"):
        for old in (PACK / folder).glob("*.json"):
            old.unlink()
    PACK.mkdir(exist_ok=True)
    overworld()
    other_worlds()
    water()
    biomes()
    shared()
    print(sum(1 for p in PACK.rglob("*.json")), "JSON files in", PACK.name)
