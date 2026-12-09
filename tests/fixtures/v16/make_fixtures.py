"""Create original test-only character artwork with known bounds and anatomy."""

from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).parent
SIZE = (256, 512)
INK = "#342728"


def courier(side=False, step=None):
    image = Image.new("RGBA", SIZE)
    draw = ImageDraw.Draw(image)
    phase = 0 if step is None else [-16, -10, 0, 12, 16, 10, 0, -12][step]
    lean = 0 if step is None else [-1, 1, 2, 1, -1, 0, 1, 0][step]
    if side:
        draw.polygon([(104, 286), (148, 284), (145 + phase, 420), (131 + phase, 451),
                      (100 + phase, 451), (109 + phase, 411), (106, 342)], "#694f40", INK, 3)
        draw.polygon([(102, 290), (146, 289), (147 - phase, 428), (140 - phase, 454),
                      (108 - phase, 453), (115 - phase, 416), (104, 345)], "#594234", INK, 3)
        for foot, tint in ((128 + phase, "#4b3532"), (128 - phase, "#35272a")):
            draw.polygon([(foot - 12, 427), (foot + 12, 425), (foot + 13, 455),
                          (foot + 7, 460), (foot - 28, 460), (foot - 30, 451),
                          (foot - 13, 441)], tint, INK, 2)
        draw.polygon([(95, 138), (116, 117), (149, 122), (168, 156), (162, 257), (146, 306),
                      (103, 307), (93, 253), (87, 183)], "#b49a77", INK, 3)
        draw.polygon([(116, 138), (147, 137), (155, 198), (141, 245), (131, 283),
                      (112, 284), (109, 264), (122, 214)], "#cfb58d", "#685245", 3)
        draw.polygon([(113, 255), (133, 255), (138, 278), (130, 291),
                      (117, 291), (111, 281)], "#b97856", INK, 2)
    else:
        for center, shift in ((99, phase), (157, -phase)):
            draw.polygon([(center - 26, 280), (center + 27, 287), (center + 23 + shift, 378),
                          (center + 15 + shift, 428), (center - 18 + shift, 430),
                          (center - 21 + shift, 368)], "#69503d", INK, 3)
            draw.polygon([(center - 14, 303), (center + 12, 306), (center + 7 + shift, 390),
                          (center - 9 + shift, 420)], "#87684f")
            draw.polygon([(center - 18 + shift, 416), (center + 18 + shift, 416), (center + 18 + shift, 447),
                          (center + 22 + shift, 458), (center - 26 + shift, 460), (center - 26 + shift, 449)],
                         "#473434", INK, 2)
            for y in (431, 435, 440):
                draw.line((center - 11 + shift, y, center + 9 + shift, y - 2), "#97735b", 2)
        draw.polygon([(84, 132), (106, 119), (148, 119), (173, 130), (189, 200),
                      (170, 303), (94, 304), (72, 202)], "#b49a77", INK, 3)
        for x, edge in ((64, 48), (190, 207)):
            draw.polygon([(x, 152), (x + 13, 179), (x + 8, 244), (x + 6, 274), (edge, 278),
                          (edge, 249), (edge + (6 if x < 100 else -6), 214)], "#cdb28d", INK, 3)
            draw.rounded_rectangle((min(x, edge), 267, max(x + 3, edge), 304), 5, "#b67a58", INK, 2)
        draw.rectangle((50, 272, 67, 283), "#242331", INK, 2)
        draw.point((59, 276), "#d8af6f")
        draw.polygon([(107, 134), (128, 153), (151, 134), (154, 168), (128, 175), (101, 166)], "#e4cb9f", "#7b634f", 2)
    draw.rectangle((108, 106, 142, 134), "#b47c55", INK, 2)
    for y in range(173, 287, 8):
        for x in range(105 + (y % 3) * 4, 151 if not side else 141, 9):
            draw.line((x, y, x + y % 5 + 1, y - 1), "#dfc59b" if (x + y) % 3 else "#9c8064")
    for y in range(324, 405, 8):
        left = 118 if side else 81
        for x in range(left, 140 if side else 177, 11):
            if side or x < 111 or x > 147:
                draw.line((x, y, x + 3, y), "#a08466")
    if side:
        draw.polygon([(103, 63 + lean), (150, 49 + lean), (162, 80), (149, 110),
                      (124, 123), (104, 113), (95, 99), (87, 91), (96, 80)], "#c18a65", INK, 2)
        draw.polygon([(91, 69), (111, 43 + lean), (126, 41 + lean), (152, 48 + lean),
                      (164, 75), (158, 107), (136, 112), (143, 74), (122, 62), (98, 78)],
                     "#524036", INK, 3)
        draw.line((108, 59, 125, 50, 151, 63, 153, 83), "#927154", 3)
        draw.rectangle((99, 80, 108, 84), "#fff1da")
        draw.rectangle((100, 81, 103, 84), "#4e4840")
        draw.line((95, 100, 111, 103), "#834b40", 2)
    else:
        draw.polygon([(94, 68), (114, 48 + lean), (147, 47 + lean), (162, 75), (155, 114),
                      (132, 126), (106, 113)], "#c98e66", INK, 3)
        draw.polygon([(93, 78), (93, 63), (104, 48 + lean), (121, 41 + lean), (143, 43 + lean),
                      (165, 59), (165, 82), (152, 88), (150, 64), (130, 59), (111, 67), (103, 87)],
                     "#514035", INK, 3)
        draw.line((102, 64, 123, 49 + lean, 144, 51 + lean, 153, 59), "#997456", 3)
        for x in (109, 138):
            draw.rectangle((x, 80, x + 10, 84), "#fff1da")
            draw.rectangle((x + 4, 80, x + 7, 84), "#4b4940")
        draw.line((120, 105, 125, 108, 138, 105), "#854f43", 2)
    return image


def bad_background(art, variant=0):
    result = Image.new("RGBA", SIZE)
    for y in range(SIZE[1]):
        shade = 246 - (y * 13 // SIZE[1]) + variant
        ImageDraw.Draw(result).line((0, y, SIZE[0] - 1, y), (shade, shade + 1, shade + 2, 255))
    mask = art.getchannel("A")
    for x, y in ((-5, 0), (5, 0), (0, -4), (0, 4), (-3, -3), (3, 3)):
        result.paste((210, 204, 196, 143), (x, y), mask)
    result.alpha_composite(art)
    draw = ImageDraw.Draw(result)
    draw.rectangle((230, 300, 236, 321), fill=(0, 0, 0, 0))
    draw.point((11, 7), fill=(167, 112, 79, 255))
    return result


def animated(side):
    frames = []
    for index in range(8):
        frame = courier(side, index)
        paletted = frame.convert("RGB").quantize(colors=255)
        clear = frame.getchannel("A").point(lambda alpha: 255 if alpha == 0 else 0)
        paletted.paste(255, mask=clear)
        frames.append(paletted)
    name = "left-walk.gif" if side else "front-walk.gif"
    frames[0].save(OUT / name, save_all=True, append_images=frames[1:], loop=0,
                   duration=130, transparency=255, disposal=2, optimize=False)


courier().save(OUT / "front.png")
courier(True).save(OUT / "left.png")
bad_background(courier()).save(OUT / "near-white.png")
bad_background(courier(step=4), 4).save(OUT / "near-white-next.png")
animated(False)
animated(True)
