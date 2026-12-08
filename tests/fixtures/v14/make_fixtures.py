"""Regenerate the original, synthetic sprite and JPEG fixtures with Pillow."""

from pathlib import Path
from io import BytesIO
import struct

from PIL import Image, ImageDraw, ImageFilter, ImageOps


HERE = Path(__file__).resolve().parent
INK = "#252739"
LEATHER = "#715148"
COAT = "#48776b"
COAT_LIGHT = "#67998a"
GOLD = "#d69c59"
SKIN = "#d3a281"
WHITE = "#ffffff"


def courier(stage=0, lift=0):
    image = Image.new("RGBA", (64, 128))
    draw = ImageDraw.Draw(image)
    step = ((-7, 7), (-5, 5), (-2, 1), (3, -3), (7, -7), (5, -5), (1, -2), (-3, 3))
    left, right = step[stage]
    for center, travel, front in ((26, left, stage < 4), (37, right, stage >= 4)):
        foot = center + travel
        end = (116 if front else 111) - lift
        draw.polygon([(center - 5, 83 - lift), (center + 5, 83 - lift), (foot + 5, end), (foot - 7, end)], fill=INK)
        draw.line((center, 85 - lift, foot, end - 5), fill=LEATHER, width=6)
        draw.rectangle((foot - 7, end - 5, foot + 7, end), fill=INK)
        draw.line((foot - 6, end - 3, foot + 6, end - 3), fill=GOLD)
    draw.polygon([(20, 46-lift), (42, 46-lift), (45, 65-lift), (44, 89-lift), (18, 89-lift), (16, 64-lift)], fill=INK)
    draw.polygon([(22, 49-lift), (40, 49-lift), (42, 64-lift), (41, 86-lift), (21, 86-lift), (19, 64-lift)], fill=COAT)
    draw.polygon([(22, 52-lift), (30, 50-lift), (28, 80-lift), (22, 84-lift)], fill=COAT_LIGHT)
    for start, reach, color in ((20, 13 + right, COAT_LIGHT), (43, 51 + left, LEATHER)):
        draw.line((start, 53-lift, reach, 76-lift), fill=INK, width=11)
        draw.line((start, 54-lift, reach, 72-lift), fill=color, width=7)
        draw.rectangle((reach-3, 73-lift, reach+3, 77-lift), fill=SKIN)
    draw.line((23, 52-lift, 43, 72-lift), fill=LEATHER, width=5)
    draw.rectangle((36, 69-lift, 47, 84-lift), fill=INK)
    draw.rectangle((38, 71-lift, 45, 81-lift), fill=GOLD)
    draw.rectangle((40, 73-lift, 43, 75-lift), fill=WHITE)
    draw.polygon([(17, 26-lift), (24, 13-lift), (38, 13-lift), (46, 26-lift), (44, 46-lift), (36, 52-lift), (25, 51-lift), (18, 43-lift)], fill=INK)
    draw.polygon([(20, 27-lift), (26, 16-lift), (36, 16-lift), (42, 24-lift), (40, 46-lift), (25, 48-lift)], fill=COAT_LIGHT)
    draw.rectangle((23, 28-lift, 38, 43-lift), fill=SKIN)
    draw.rectangle((23, 35-lift, 38, 43-lift), fill=LEATHER)
    draw.line((24, 30-lift, 27, 30-lift), fill=WHITE, width=2)
    draw.line((32, 30-lift, 35, 30-lift), fill=WHITE, width=2)
    draw.line((34, 30-lift, 34, 31-lift), fill=INK)
    draw.line((27, 39-lift, 34, 39-lift), fill=GOLD, width=2)
    return image


def generated(stage, drift=0, lift=0, scale=3):
    raw = courier(stage, lift).resize((64*scale, 128*scale), Image.Resampling.NEAREST)
    mask = raw.getchannel("A")
    canvas = Image.new("RGB", (512, 512), WHITE)
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((0, 0, 180, 490), fill="#f8f8f8")
    draw.rectangle((350, 0, 511, 490), fill="#fcfcfc")
    at = ((512-raw.width)//2+drift, 58)
    canvas.paste("#dedede", at, mask.filter(ImageFilter.MaxFilter(13)))
    canvas.paste("#e9e9e9", at, mask.filter(ImageFilter.MaxFilter(7)))
    canvas.paste(raw.convert("RGB"), at, mask)
    draw.point((15 + stage, 15), fill="#655862")
    return canvas


def gif(filename, frames):
    frames[0].save(HERE / filename, save_all=True, append_images=frames[1:], duration=[130]*8, loop=0, disposal=1, optimize=True)


courier().save(HERE / "approved-courier.png")
generated(0).save(HERE / "white-background.png")
gif("complete-walk.gif", [generated(index) for index in range(8)])
gif("one-sided-walk.gif", [generated(index % 4, drift=(-9, 10, 2, 14, 0, -8, 8, 0)[index], scale=2 if index in (2, 4) else 3) for index in range(8)])
gif("jump-and-drift.gif", [generated(index, drift=index*3, lift=(0, 2, 7, 13, 16, 11, 5, 0)[index]) for index in range(8)])

photo = Image.new("RGB", (96, 144), "#e2c9a2")
art = ImageDraw.Draw(photo)
art.rectangle((0, 0, 31, 32), fill="#c33134")
art.rectangle((63, 0, 95, 32), fill="#309747")
art.rectangle((0, 111, 31, 143), fill="#2945b5")
art.rectangle((63, 111, 95, 143), fill="#ebc72d")
photo.paste(courier().convert("RGB"), (16, 8), courier().getchannel("A"))
inverse = (None, Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.ROTATE_180, Image.Transpose.FLIP_TOP_BOTTOM,
           Image.Transpose.TRANSPOSE, Image.Transpose.ROTATE_90, Image.Transpose.TRANSVERSE, Image.Transpose.ROTATE_270)
for orientation, transform in enumerate(inverse, 1):
    endian = "<" if orientation % 2 else ">"
    marker = b"II" if endian == "<" else b"MM"
    exif = b"Exif\0\0" + marker + struct.pack(endian + "HIHHHIHHI", 42, 8, 1, 274, 3, 1, orientation, 0, 0)
    file = HERE / f"orientation-{orientation}.jpg"
    encoded = BytesIO()
    (photo.transpose(transform) if transform is not None else photo).save(encoded, format="JPEG", quality=94, subsampling=0)
    jpeg = encoded.getvalue()
    file.write_bytes(jpeg[:2] + b"\xff\xe1" + struct.pack(">H", len(exif) + 2) + exif + jpeg[2:])
    opened = Image.open(file)
    opened.load()
    upright = opened if opened.getpixel((10, 10))[0] > 160 and opened.size == photo.size else ImageOps.exif_transpose(opened)
    assert upright.size == photo.size and upright.getpixel((10, 10))[0] > 160
