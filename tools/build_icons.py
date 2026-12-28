"""Rasterize the two static icon families for LÖVE's Image loader."""

from pathlib import Path

from resvg_py import svg_to_bytes


ASSETS = Path(__file__).resolve().parents[1] / "engine/assets"


def build(family):
    output = ASSETS / "img/icons" / family
    output.mkdir(parents=True, exist_ok=True)
    sources = sorted((ASSETS / "icons" / family).glob("*.svg"))
    if not sources:
        raise FileNotFoundError(f"No SVG icons found for {family}")
    for source in sources:
        svg = source.read_text(encoding="utf-8").replace("currentColor", "#ffffff")
        png = svg_to_bytes(svg_string=svg, width=96, height=96, skip_system_fonts=True)
        (output / source.with_suffix(".png").name).write_bytes(png)
    print(f"{family}: {len(sources)} icons")


if __name__ == "__main__":
    build("doodle")
    build("dooicons-stroke")
