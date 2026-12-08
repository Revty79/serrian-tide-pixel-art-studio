"""Independently check Pass 9 Atlas and portable package exports."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import struct


def expect(value, explanation):
    if not value:
        raise ValueError(explanation)


def json_file(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sibling(folder, name):
    expect(isinstance(name, str) and Path(name).name == name and not any(c in name for c in "/\\:"),
           f"Invalid sibling name: {name!r}")
    target = folder / name
    expect(target.is_file(), f"Missing {target}")
    return target


def dimensions(path):
    with path.open("rb") as stream:
        part = stream.read(26)
    expect(part.startswith(b"\x89PNG\r\n\x1a\n") and len(part) >= 26, f"Invalid PNG {path}")
    result = list(struct.unpack(">II", part[16:24]))
    expect(all(1 <= side <= 4096 for side in result), f"Invalid dimensions for {path}")
    return result


def apng_durations(path):
    frames = []
    with path.open("rb") as stream:
        stream.seek(8)
        while header := stream.read(8):
            expect(len(header) == 8, f"Truncated PNG {path}")
            size, chunk = struct.unpack(">I4s", header)
            if chunk == b"fcTL":
                data = stream.read(size)
                num, den = struct.unpack(">HH", data[20:24])
                frames.append(num * 1000 / (den or 100))
                stream.seek(4, 1)
            else:
                stream.seek(size + 4, 1)
    return frames


def verify_atlas(path):
    package = json_file(path)
    expect(package.get("format") == "pixel-art-studio-atlas-interchange" and package.get("version") == 1,
           "Unknown Atlas interchange format")
    result = {"artwork": 0, "png": 0, "tiles": 0, "regions": 0, "different_footprints": 0, "animated_tiles": 0}
    for item in package["items"]:
        result["artwork"] += 1
        paths = set()
        for entry in item["files"]:
            resolved = sibling(path.parent, entry["path"])
            expect(resolved not in paths, f"Repeated file {resolved}")
            paths.add(resolved)
            if resolved.suffix.lower() == ".png":
                expect(entry["size"] == dimensions(resolved), f"PNG manifest size mismatch {resolved}")
                result["png"] += 1
        if "tiles" in item:
            tiled = json_file(sibling(path.parent, item["tiles"]))
            expect(tiled["format"] == "pixel-art-studio-tiles", "Unknown tile format")
            sheets = [dimensions(sibling(path.parent, sheet["file"])) for sheet in tiled["sheets"]]
            for tile in tiled["tiles"]:
                x, y, w, h = tile["rect"]
                sw, sh = sheets[tile["sheet"]]
                expect(x >= 0 and y >= 0 and x + w <= sw and y + h <= sh, f"Invalid tile rectangle {tile['name']}")
                expect([w, h] == tiled["tile_size"] and len(tile["edges"]) == 4, "Tile dimensions or connections mismatch")
                result["tiles"] += 1
        if "sections" in item:
            arrangement = json_file(sibling(path.parent, item["sections"]))
            expect(arrangement["format"] == "pixel-art-studio-sections", "Unknown section format")
            section_ids = {section["id"] for section in arrangement["sections"]}
            for pair in arrangement["touching"]:
                expect(all(key in section_ids for key in pair), "Unknown neighboring section")
            for section in arrangement["sections"]:
                expected = section["drawing_size"]
                expect(expected == dimensions(sibling(path.parent, section["picture"])), "Section pixels mismatch")
                sibling(path.parent, section["drawing"])
                result["regions"] += 1
                result["different_footprints"] += expected != section["rect"][2:]
        for tile in item.get("animated_tiles", []):
            resolved = sibling(path.parent, tile["file"])
            expect(dimensions(resolved) == tile["size"], "Animated tile size mismatch")
            expect(apng_durations(resolved) == tile["durations_ms"], "Animated tile timing mismatch")
            result["animated_tiles"] += 1
    return result


def verify_portable(path):
    with path.open("rb") as stream:
        expect(stream.read(8) == b"PXPACK1\n", "Unsupported portable package")
        length = struct.unpack("<I", stream.read(4))[0]
        expect(1 < length <= 32 * 1024 * 1024, "Invalid manifest size")
        data = json.loads(stream.read(length))
        expect(data["version"] == 1 and data["kind"] in {"backup", "transfer"}, "Unknown portable version")
        entries = {}
        total = 0
        for file in data["files"]:
            name = file["name"]
            expect(re.fullmatch(r"[0-9a-f]{32}\.(pixelstudio|pixelassembly|pixelpiece|pixelbuild|pixelcharacter|pixelmotion|pixelcollection|png|jpg|jpeg)", name), "Unsafe file name")
            expect(name not in entries and isinstance(file["bytes"], int), "Duplicate file or invalid size")
            expect(0 < file["bytes"] <= 336 * 1024 * 1024, "Invalid file size")
            remaining = file["bytes"]
            checksum = hashlib.sha256()
            while remaining:
                chunk = stream.read(min(remaining, 1024 * 1024))
                expect(chunk, f"Truncated package entry {name}")
                checksum.update(chunk)
                remaining -= len(chunk)
            expect(checksum.hexdigest() == file["sha256"], f"Checksum mismatch {name}")
            entries[name] = True
            total += file["bytes"]
        expect(not stream.read(1), "Unexpected trailing data")
    used = {item["file"] for item in data["records"]}
    used.update(version["file"] for item in data["records"] for version in item["revisions"])
    expect(used == set(entries), "Artwork or revision entries are missing")
    return {"kind": data["kind"], "files": len(entries), "projects": len(data["projects"]),
            "collections": len(data["collections"]), "bytes": total}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("kind", choices=["atlas", "portable"])
    parser.add_argument("file", type=Path)
    args = parser.parse_args()
    report = verify_atlas(args.file) if args.kind == "atlas" else verify_portable(args.file)
    print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    main()
