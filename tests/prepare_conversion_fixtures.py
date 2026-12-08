"""Prepare optional picture-conversion fixtures with Pillow.

Place NE2_50M_SR_W.zip, the USGS Grand Prismatic original JPEG, and the
cartographer PNG in the supplied folder. The conversion suite accepts that
folder as --samples. The studio itself has no Pillow dependency.
"""

from io import BytesIO
from math import cos, pi, sin
from pathlib import Path
from sys import argv
from zipfile import ZipFile

from PIL import Image, ImageDraw, ImageOps


def prepare(folder: Path) -> None:
    with ZipFile(folder / "natural-earth.zip") as archive:
        member = next(name for name in archive.namelist() if name.lower().endswith(".tif"))
        with Image.open(BytesIO(archive.read(member))) as raster:
            world = raster.convert("RGB")
    ImageOps.pad(
        world, (793, 426), method=Image.Resampling.LANCZOS, color=(146, 183, 206)
    ).save(folder / "world-793x426.png")
    ImageOps.fit(world, (4096, 4096), method=Image.Resampling.LANCZOS).save(folder / "world-4096.png")

    with Image.open(folder / "grand-prismatic-original.jpg") as original:
        photo = original.convert("RGB")
    photo.thumbnail((1800, 1800), Image.Resampling.LANCZOS)
    photo.save(folder / "grand-prismatic.jpg", quality=94)

    circle = Image.new("RGB", (1152, 1152), (26, 22, 39))
    draw = ImageDraw.Draw(circle)
    center = 576

    def point(radius: int, angle: float) -> tuple[float, float]:
        return center + cos(angle) * radius, center + sin(angle) * radius

    for radius in (134, 152, 245, 250, 369, 378, 432, 441, 480, 493, 511):
        draw.ellipse(
            (center - radius, center - radius, center + radius, center + radius),
            outline=(228, 169 + radius % 33, 86 + radius % 42),
            width=1 + radius % 3,
        )
    for tick in range(180):
        angle = 2 * pi * tick / 180
        draw.line((point(494, angle), point(505 if tick % 5 else 524, angle)), fill=(255, 208, 126))
    for mark in range(24):
        angle = 2 * pi * mark / 24
        draw.line(
            (point(161, angle), point(413, angle + pi / 3), point(266, angle + pi / 2), point(161, angle)),
            fill=(230, 163, 76),
            width=2,
        )
        x, y = point(461, angle)
        draw.line([(x - 7, y - 10), (x + 6, y + 8), (x, y + 13), (x + 6, y + 17)], fill=(243, 204, 129), width=2)
    for offset in (0, pi / 8, pi / 4):
        vertices = [point(429, offset + 2 * pi * i / 8) for i in range(8)]
        draw.line(vertices + [vertices[0]], fill=(255, 217, 146), width=2)
    draw.polygon([point(123, 2 * pi * i / 16) for i in range(16)], outline=(255, 217, 146), width=3)
    circle.save(folder / "golden-fine-lines.png")


if __name__ == "__main__":
    prepare(Path(argv[1]))
