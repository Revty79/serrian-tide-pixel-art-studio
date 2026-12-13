"""Independently decode the movement review. Requires Pillow. Writes no images."""
import hashlib
import json
import re
import sys
from pathlib import Path

from PIL import Image


def islands(image, detail=False):
    """8-connected alpha >= 128. Track runs, including diagonal contacts."""
    alpha = image.getchannel("A").point([0]*128 + [255]*128)
    width = image.width
    mask = alpha.tobytes()
    parent, area, points = [], [], []

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    previous = []
    for y in range(0, len(mask), width):
        row = []
        for match in re.finditer(b"\xff+", mask[y:y+width]):
            x1, x2 = match.span()
            i = len(parent)
            parent.append(i)
            points.append((x1, y//width))
            area.append(x2 - x1)
            row.append((x1, x2, i))
            for left, right, j in previous:
                if left > x2:
                    break
                if right < x1:
                    continue
                j = root(j)
                if j != i:
                    parent[j] = i
                    area[i] += area[j]
        previous = row
    sizes = sorted(n for i, n in enumerate(area) if i == parent[i])
    assert sizes, "Empty silhouette"
    if detail:
        return [(points[i], n) for i, n in enumerate(area) if i == parent[i] and n < sizes[-1]]
    return len(sizes)-1, sum(n <= 16 for n in sizes[:-1])


def inspect(folder, name):
    data = json.loads((folder / (name+"-sheet.frames.json")).read_text("utf8"))
    pages = []
    for entry in data["sheets"]:
        with Image.open(folder / entry["file"]) as source:
            assert source.size == (entry["width"], entry["height"])
            pages.append(source.convert("RGBA"))
    hashes, counts = set(), []
    with Image.open(folder / (name+"-loop.png")) as movie:
        assert movie.n_frames == len(data["frames"]) and movie.info["loop"] == 0
        for i, frame in enumerate(data["frames"]):
            movie.seek(i)
            assert round(movie.info["duration"]) == frame["duration_ms"]
            x, y, w, h = (frame[key] for key in ("x","y","width","height"))
            assert (w,h) == movie.size
            page = pages[frame["sheet"]]
            assert 0 <= x <= page.width-w and 0 <= y <= page.height-h
            actual = movie.convert("RGBA")
            assert actual.getchannel("A").getextrema() == (0,255)
            raw = actual.tobytes()
            assert raw == page.crop((x,y,x+w,y+h)).tobytes(), (name, i)
            hashes.add(hashlib.sha256(raw).digest())
            counts.append(islands(actual))
            if counts[-1][0]:
                print(name, i+1, "island sample (x, y) and area", islands(actual, True))
        # These specific fixtures have no intentional floating parts.
        # A jewelry or effects fixture would need its own expectation.
        assert all(count == (0,0) for count in counts), (name, counts)
        assert len(hashes) > 2
        print(name, movie.n_frames, "RGBA + timing match, unique",len(hashes),
              "max extra islands / tiny", *map(max, zip(*counts)),
              "frames with tiny", [i+1 for i, (_, n) in enumerate(counts) if n])


if __name__ == "__main__":
    main, extra = map(Path, sys.argv[1:])
    for view in ("Front", "Left"):
        for folder, suffix in [(main,""), (main,"-rigid"), (main,"-before"), (main,"-after"),
                               (extra,"-layered"), (extra,"-3D")]:
            with Image.open(folder / (view+suffix+".png")) as source:
                print(view+suffix, "other / tiny islands", *islands(source))
                if suffix in ("", "-after"):
                    assert islands(source) == (0,0), view+suffix
    sizes = set()
    for path in sorted(extra.glob("Scout-*-rest.png")):
        with Image.open(path) as rest, Image.open(str(path).replace("-rest.", "-pose.")) as moved:
            assert rest.size == moved.size and "x".join(map(str,rest.size)) in path.name
            sizes.add(rest.size)
            assert islands(rest) == islands(moved) == (0,0), path
            print(path.stem, "colors", len(rest.getcolors(rest.width*rest.height)),
                  "rest and pose islands", islands(rest), islands(moved))
    assert sizes == {(64,128),(128,256),(256,512),(512,1024),(1024,1024)}
    for name in ("Wave","Walk"):
        inspect(main,name)
    for name in ("Run","Sit","Crouch","Lantern","Run-3D"):
        inspect(extra,name)
