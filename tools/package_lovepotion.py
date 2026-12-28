"""Fuse Wave Engine projects with a local LÖVE Potion 3.0.2 Switch release ZIP."""

import argparse
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile

from package_love import DIST, ROOT, engine_files, project_root, tracked


PORT = ROOT / "tools/lovepotion"
SWITCH_RUNTIME_SHA256 = "280c3c4f1658e75bf13601adb5cb4f45d1d254a90a00c5f182939e5f4e989e70"
KEEP_IN_STRIPPED = {
    "engine/graphics/rbx/init.lua",
    "engine/services/oss/menori/modules/libs/json.lua",
}


def write_game(bundle, project, name):
    bundle.writestr("wave_project.lua", f'return "{name}"\n')
    for path in ("main.lua", "conf.lua", "LOVEPOTION-LICENSE.md"):
        bundle.write(PORT / path, path)
    app = project.resolve() if project.is_dir() else project_root(name)
    paths = [p for p in ("projects/" + name, "projects/_common") if (app / p).exists()]
    for path in tracked(app, *paths):
        bundle.write(app / path, path)
    for path in engine_files():
        if path.startswith(("engine/graphics/rbx/", "engine/services/oss/menori/")) and path not in KEEP_IN_STRIPPED:
            continue
        bundle.write(ROOT / path, path)
    for path in ("engine/init.lua", "engine/compat_lovepotion.lua",
                 f"projects/{name}/config.lua", f"projects/{name}/main.lua"):
        bundle.getinfo(path)


def build(project, runtime, output_dir=DIST / "lovepotion"):
    name = project.resolve().name if project.is_dir() else str(project)
    if not re.fullmatch(r"[A-Za-z0-9_-]+", name):
        raise ValueError("Pass a showcase name or an existing standalone project directory")
    output = output_dir / (name + ".nro")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        fused = Path(temp) / output.name
        game = Path(temp) / "game.love"
        # Keep ZIP offsets relative to the game's start. The native runtime
        # locates its appended archive using the end-of-directory record.
        with runtime.open("rb") as source:
            if hashlib.sha256(source.read()).hexdigest() != SWITCH_RUNTIME_SHA256:
                raise ValueError("Expected the official LÖVE Potion 3.0.2 Switch release ZIP")
            with zipfile.ZipFile(source) as release:
                with release.open("lovepotion.nro") as binary, fused.open("wb") as out:
                    shutil.copyfileobj(binary, out)
        with zipfile.ZipFile(game, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as bundle:
            write_game(bundle, project, name)
        with game.open("rb") as source, fused.open("ab") as out:
            shutil.copyfileobj(source, out)
        with zipfile.ZipFile(fused) as check:
            bad = check.testzip()
            if bad is not None:
                raise ValueError(f"Corrupt game entry: {bad}")
        fused.replace(output)
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("projects", type=Path, nargs="+",
                        help="showcase2d, showcase3d, or standalone project directories")
    parser.add_argument("--runtime", required=True, type=Path, help="Official Switch runtime ZIP")
    parser.add_argument("--target", choices=("switch",), default="switch")
    parser.add_argument("--output-dir", type=Path, default=DIST / "lovepotion", help="Directory for the .nro files")
    args = parser.parse_args()
    try:
        out_dir = args.output_dir.resolve()
        for project in args.projects:
            print(build(project, args.runtime, out_dir), flush=True)
    except (ValueError, KeyError, OSError, zipfile.BadZipFile, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
