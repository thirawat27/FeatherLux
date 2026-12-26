"""Builds the file of a release. The website looks for exactly this name, so never change it.

Run:  python tools/build_packs.py [OUTPUT_FOLDER]      (default: dist)
"""
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "FeatherLux-Java.zip"
EXTRA = {ROOT / "LICENSE": "LICENSE.txt", ROOT / "docs/assets/shader.png": "pack.png"}


def build(output):
    output.mkdir(parents=True, exist_ok=True)
    source = ROOT / "java"
    if not (source / "shaders/shaders.properties").exists():
        raise SystemExit("java/shaders/shaders.properties is missing")
    files = [*sorted(p for p in source.rglob("*") if p.is_file()), *EXTRA]
    folders = sorted(p.relative_to(source).as_posix() + "/" for p in source.rglob("*") if p.is_dir())
    with zipfile.ZipFile(output / NAME, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        # OptiFine only finds the Nether and the End when their folders have entries of their own.
        for folder in folders:
            archive.writestr(zipfile.ZipInfo(folder, (2025, 1, 1, 0, 0, 0)), b"")
        for path in files:
            inside = EXTRA.get(path) or path.relative_to(source).as_posix()
            # A fixed date makes the same source give the same file.
            item = zipfile.ZipInfo(inside, (2025, 1, 1, 0, 0, 0))
            item.compress_type, item.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
            archive.writestr(item, path.read_bytes())
    return len(files)


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "dist")
    print(f"{NAME}: {build(output)} files, {(output / NAME).stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
