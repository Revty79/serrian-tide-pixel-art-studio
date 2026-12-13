"""Independently compare the seven exported walking poses and their sheet."""
from pathlib import Path
import sys

from PIL import Image


def verify(folder: Path) -> None:
    frames = sorted(folder.glob("Walk-*.png"))
    assert len(frames) == 7
    with Image.open(folder / "Strip.png") as atlas:
        assert atlas.size == (1024, 1024) and atlas.mode == "RGBA"
        unique = set()
        brass = set()
        for i, file in enumerate(frames):
            x = i % 4 * 256
            y = i // 4 * 512
            with Image.open(file) as frame:
                assert frame.size == (256, 512) and frame.mode == "RGBA"
                assert frame.getchannel("A").getextrema() == (0, 255)
                assert frame.tobytes() == atlas.crop((x, y, x + 256, y + 512)).tobytes()
                unique.add(frame.tobytes())
                # The distinctive hat trim must survive compositing and follow the head.
                pixels = frame.load()
                trim = frozenset((x, y) for y in range(80) for x in range(256)
                                 if pixels[x, y] == (214, 162, 81, 255))
                assert len(trim) > 100
                brass.add(trim)
        assert len(brass) >= 3
        assert len(unique) >= 4
        assert atlas.crop((768, 512, 1024, 1024)).getbbox() is None
        print(folder.name, "seven matching RGBA frames,", len(unique), "distinct pictures, empty eighth cell")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("Pass the prepared walk output folder.")
    for path in sys.argv[1:]:
        verify(Path(path))
