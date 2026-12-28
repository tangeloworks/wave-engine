"""Build a self-contained LÖVE archive without relying on a mobile Git client."""

import argparse
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PROJECT_ROOT = ROOT.parent.parent if ROOT.parent.name == "vendor" else ROOT
DIST = PROJECT_ROOT.parent / "dist"


def tracked(root, *paths):
    files = subprocess.check_output(["git", "ls-files", "-z", "--", *paths], cwd=root)
    for entry in files.decode("utf-8").split("\0"):
        if not entry:
            continue
        source = root / entry
        if (not source.is_file() or source.is_symlink() or not source.resolve().is_relative_to(root)
                or source.name.startswith(".env") or source.suffix.lower() in (".pem", ".key", ".p12")):
            raise ValueError(f"Missing or unsafe package input: {entry}")
        yield entry


def engine_files():
    for entry in tracked(ROOT, "bootstrap.lua", "engine", "LICENSE", "THIRD_PARTY_NOTICES.md"):
        if entry.startswith("engine/assets/icons/") and entry.endswith(".svg"):
            png = Path(entry.replace("/icons/", "/img/icons/")).with_suffix(".png")
            if (ROOT / png).is_file() and (ROOT / png).resolve().is_relative_to(ROOT):
                yield png.as_posix()
        else:
            yield entry


def project_root(name):
    if name not in ("showcase2d", "showcase3d"):
        return ROOT
    # The optional showcase checkout can sit beside this repo or own it as a submodule.
    root = ROOT.parent.parent if ROOT.parent.name == "vendor" else ROOT.parent / "wave-showcases"
    if not (root / "projects" / name / "config.lua").is_file():
        raise ValueError(f"Missing {name}. Check out wave-showcases at {root}")
    return root


def build(project, engine, output_dir=DIST):
    standalone = project.is_dir()
    name = project.resolve().name if standalone else str(project)
    if not re.fullmatch(r"[\w-]+", name):
        raise ValueError(f"Invalid project name: {name}")
    app = project.resolve() if standalone else project_root(name)
    prefix = "vendor/wave-engine/" if standalone else ""
    output = output_dir / (name + ".love")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        archive = Path(temp) / output.name
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as bundle:
            paths = ("projects",) if standalone else ("projects/" + name, "projects/_common")
            launcher = app if standalone else ROOT
            for entry in tracked(launcher, "main.lua", "conf.lua"):
                bundle.write(launcher / entry, entry)
            for entry in tracked(app, *paths):
                bundle.write(app / entry, entry)
            for entry in engine:
                bundle.write(ROOT / entry, prefix + entry)
            for required in ("conf.lua", "main.lua", "projects/" + name + "/config.lua", "projects/" + name + "/main.lua",
                             prefix + "bootstrap.lua", prefix + "engine/init.lua"):
                bundle.getinfo(required)
        archive.replace(output)
    print(output, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("projects", type=Path, nargs="+", help="showcase name or standalone checkout path")
    parser.add_argument("--output-dir", type=Path, default=DIST, help="Directory for the .love files")
    args = parser.parse_args()
    try:
        engine = list(engine_files())
        for project in args.projects:
            build(project, engine, args.output_dir.resolve())
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
