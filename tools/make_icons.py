#!/usr/bin/env python3
"""Cuts the rendered icon (art/icon.py) into all sizes for the web app and for Windows. Needs Pillow.

    python3 tools/make_icons.py /tmp/icon.png

Chrome only looks at a new icon when its address changes. So after a new picture, raise the number in
the file names here, in web/manifest.webmanifest and in web/shell.html.
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
VERSION = 2


def cut(image: Image.Image, size: int, edge: float, corner: float = 0.2) -> Image.Image:
    """Leaves out the edge (share of the width) and rounds the corners."""
    n = image.width
    e = round(n * edge)
    small = image.crop((e, e, n - e, n - e)).resize((size, size), Image.LANCZOS)
    if size <= 64:
        small = small.filter(ImageFilter.UnsharpMask(0.6, 70, 0))
    if corner:
        mask = Image.new("L", (size * 8, size * 8))
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 8 - 1, size * 8 - 1), size * 8 * corner, fill=255)
        small.putalpha(mask.resize((size, size), Image.LANCZOS))
    return small


def main(source: str) -> None:
    image = Image.open(source).convert("RGB")
    web = ROOT / "web"
    cut(image, 512, 0.07).save(web / f"icon-{VERSION}-512.png", optimize=True)
    cut(image, 192, 0.07).save(web / f"icon-{VERSION}-192.png", optimize=True)
    # Android and iPads cut out their own shape.
    cut(image, 512, 0, 0).save(web / f"icon-{VERSION}-maskable-512.png", optimize=True)
    cut(image, 180, 0.05, 0).save(web / f"icon-{VERSION}-apple-180.png", optimize=True)
    cut(image, 256, 0.07).save(ROOT / "assets" / "icon.png", optimize=True)
    # The smaller the picture, the closer the box.
    sizes = {256: 0.07, 128: 0.07, 64: 0.10, 48: 0.13, 32: 0.15, 24: 0.16, 16: 0.17}
    frames = [cut(image, size, edge, 0.16) for size, edge in sizes.items()]
    frames[0].save(ROOT / "assets" / "icon.ico", sizes=[f.size for f in frames], append_images=frames[1:])


if __name__ == "__main__":
    main(sys.argv[1])
