"""Builds the files of a release. The website looks for exactly these names, so never change them.

Run:  python tools/build_packs.py [OUTPUT_FOLDER]      (default: dist)
"""
import json
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKS = {"FeatherLux-Java.zip": ("java", "shaders/shaders.properties"),
         "FeatherLux-Bedrock.mcpack": ("bedrock", "manifest.json")}


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "dist")
    output.mkdir(parents=True, exist_ok=True)
    for name, (folder, needed) in PACKS.items():
        source = ROOT / folder
        if not source.exists():
            print(f"{name}: skipped, there is no {folder} folder")
            continue
        if not (source / needed).exists():
            raise SystemExit(f"{folder}/{needed} is missing")
        files = sorted(p for p in source.rglob("*") if p.is_file())
        for path in files:
            if path.suffix == ".json":
                json.loads(path.read_text(encoding="utf-8"))
        with zipfile.ZipFile(output / name, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            extra = {ROOT / "LICENSE": "LICENSE.txt"}
            if folder == "java":
                extra[ROOT / "docs/assets/shader.png"] = "pack.png"
            for path in [*files, *extra]:
                inside = extra.get(path) or path.relative_to(source).as_posix()
                # A fixed date makes the same source give the same file.
                item = zipfile.ZipInfo(inside, (2025, 1, 1, 0, 0, 0))
                item.compress_type, item.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
                archive.writestr(item, path.read_bytes())
        print(f"{name}: {len(files) + len(extra)} files, {(output / name).stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
