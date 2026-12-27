"""Compiles the Java pack in every combination worth checking.

Every installed OptiFine is tried with both zips as they are, and with the lowest and the highest profile.
The newest one is also tried with every profile, every switch flipped, every named choice,
all sliders at both ends, pretending to be other game versions, and imitating Iris.

Run:  python tools/check_all.py OUTPUT_FOLDER
"""
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import build_packs
import check_java

WORKERS = 4
OTHER_GAMES = ["12100", "12102", "12109", "260102", "260200", "260300"]


def options():
    text = (check_java.ROOT / "java/shaders/lib/settings.glsl").read_text(encoding="utf-8")
    switches = {n: not off for off, n in re.findall(r"^(//)?#define ([A-Z]\w+) //", text, re.M)}
    numbers = {n: v.split() for n, v in re.findall(r"^(?:#define|const \w+) (\w+) [^\[\n]+\[(.+)\]$", text, re.M)}
    return switches, numbers


def main():
    root = Path(sys.argv[1]).resolve()
    found = [p.name for p in (check_java.MINECRAFT / "versions").glob("*-OptiFine_*") if (p / f"{p.name}.json").exists()]
    found.sort(key=lambda name: [int(n) for n in re.findall(r"\d+", name)])
    found = list({name.split("-")[0]: name for name in found}.values())  # the newest edition for each game version
    with ThreadPoolExecutor(WORKERS) as pool:
        paths = dict(zip(found, pool.map(lambda v: check_java.prepare(v, root / v), found)))
    newest = found[-1]
    switches, numbers = options()
    jobs = [(v, label, changes, "") for v in found
            for label, changes in (("default", []), ("Lite", []), ("POTATO", ["PROFILE=POTATO"]), ("ULTRA", ["PROFILE=ULTRA"]))]
    jobs += [(newest, p, [f"PROFILE={p}"], "") for p in ("LOW", "MEDIUM", "HIGH")]
    jobs += [(newest, f"{n}={'false' if on else 'true'}", [f"{n}={'false' if on else 'true'}"], "") for n, on in switches.items()]
    jobs += [(newest, f"{n}={v}", [f"{n}={v}"], "") for n in ("CLOUDS", "DEBUG_VIEW") for v in numbers[n]]
    jobs += [(newest, "sliders lowest", [f"{n}={v[0]}" for n, v in numbers.items()], ""),
             (newest, "sliders highest", [f"{n}={v[-1]}" for n, v in numbers.items()], ""),
             (newest, "everything on", [f"{n}=true" for n in switches], "")]
    jobs += [(newest, f"as game {g}", [], g) for g in OTHER_GAMES]
    jobs += [(newest, f"like Iris, {p}", [f"PROFILE={p}"], "iris") for p in ("POTATO", "LOW", "MEDIUM", "HIGH", "ULTRA")]

    def run(item):
        index, (version, label, changes, game) = item
        done = check_java.check(paths[version], root / "runs" / str(index), changes, "" if game == "iris" else game, game == "iris",
                                [*build_packs.PACKS][label == "Lite"])
        result = re.search(r"RESULT (\d+)/(\d+)", done.stdout)
        good = done.returncode == 0 and result and result[1] == result[2] and "WARN" not in done.stdout
        print(f"{'ok  ' if good else 'FAIL'} {version.split('-')[0]:8} {label:28} {result[0] if result else 'no result'}", flush=True)
        if not good:
            print((done.stdout + done.stderr)[:1200], flush=True)
        return bool(good)

    with ThreadPoolExecutor(WORKERS) as pool:
        results = list(pool.map(run, enumerate(jobs)))
    print(f"{sum(results)} of {len(results)} combinations passed on {', '.join(found)}")
    raise SystemExit(not all(results))


if __name__ == "__main__":
    main()
