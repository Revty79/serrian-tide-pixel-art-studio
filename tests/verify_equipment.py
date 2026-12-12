"""Check an exported equipment set without loading the studio or its data model."""
from pathlib import Path
import json
import sys
from PIL import Image


def verify(folder):
    info = json.loads((folder / "equipment.json").read_text(encoding="utf-8"))
    assert info["format"] == "pixel-studio-equipment" and info["version"] == 1
    size = tuple(info["canvas"])
    parts = info["parts"]
    assert parts == ["base", "combined"] + [row["layer"] for row in info["equipment"]]
    assert info["direction"] and info["family"] and info["movement"]
    assert len(info["origin"]) == 2 and 0 <= info["ground"] < size[1]
    sheets = {key: Image.open(folder / f"{key}.png").convert("RGBA") for key in parts}
    assert len({sheet.size for sheet in sheets.values()}) == 1
    for index, frame in enumerate(info["frames"]):
        assert index == frame["index"] and frame["ms"] > 0
        x, y = frame["x"], frame["y"]
        result = Image.new("RGBA", size)
        images = {}
        for name in parts:
            separate = Image.open(folder / f"{name}-{index:03}.png").convert("RGBA")
            assert separate.size == size
            region = sheets[name].crop((x, y, x + size[0], y + size[1]))
            assert separate.tobytes() == region.tobytes()
            images[name] = separate
        assert sorted(frame["order"]) == sorted(set(parts) - {"combined"})
        for name in frame["order"]:
            result.alpha_composite(images[name])
        assert result.tobytes() == images["combined"].tobytes(), index
    print(folder, "RGBA matches", len(info["frames"]), "frames", len(parts), "sheets",
          [f["ms"] for f in info["frames"]], info["origin"], info["ground"])


for path in sys.argv[1:]:
    verify(Path(path))
