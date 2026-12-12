"""Rebuild the horizontal TeamSpark SVG and transparent PNGs with ImageMagick + librsvg."""
from pathlib import Path
from subprocess import run

assets = Path(__file__).resolve().parents[1] / "gallery-assets"
mark = assets / "teamspark-mark.svg"
logo = assets / "teamspark-logo.svg"
if __name__ == "__main__":
    symbol = mark.read_text(encoding="utf-8").split("<!-- symbol -->")[1]
    template = logo.read_text(encoding="utf-8").split("<!-- symbol -->")
    template[1] = symbol
    art = "<!-- symbol -->".join(template)
    logo.write_bytes(art.encode())
    light = assets / "teamspark-logo-light-bg.svg"
    light.write_bytes(art.replace("#fff", "#0b2729").replace("#d7e9d1", "#24736c")
                      .replace("#edbb4e", "#ae660e").encode())
    for source in (mark, logo, light):
        run(["magick", "-background", "none", "RSVG:" + str(source),
             "-strip", "PNG32:" + str(source.with_suffix(".png"))], check=True)
