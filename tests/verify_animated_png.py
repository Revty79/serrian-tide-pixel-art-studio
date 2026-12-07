"""Verify Pixel Art Studio's full-canvas RGBA APNG export independently."""

import argparse
import binascii
import json
import struct
import zlib
from pathlib import Path


def chunks(path):
    contents = path.read_bytes()
    assert contents[:8] == b"\x89PNG\r\n\x1a\n", "Missing PNG signature"
    at = 8
    while at + 12 <= len(contents):
        length, kind = struct.unpack_from(">I4s", contents, at)
        end = at + 8 + length
        assert end + 4 <= len(contents), f"Truncated {kind!r}"
        payload = contents[at + 8:end]
        crc, = struct.unpack_from(">I", contents, end)
        assert binascii.crc32(kind + payload) == crc, f"CRC error in {kind!r}"
        yield kind, payload
        at = end + 4
        if kind == b"IEND":
            assert at == len(contents), "Unexpected PNG trailer"
            return
    raise AssertionError("Missing IEND")


def paeth(left, above, upper_left):
    estimate = left + above - upper_left
    candidates = (left, above, upper_left)
    return min(candidates, key=lambda candidate: abs(estimate - candidate))


def pixels(blocks, width, height):
    encoded = zlib.decompress(b"".join(blocks))
    stride = width * 4
    assert len(encoded) == height * (stride + 1), "Wrong decompressed image size"
    prior = bytearray(stride)
    result = bytearray()
    for start in range(0, len(encoded), stride + 1):
        method = encoded[start]
        assert 0 <= method <= 4, "Unknown PNG scanline filter"
        row = bytearray(encoded[start + 1:start + 1 + stride])
        for index in range(stride):
            left = row[index - 4] if index >= 4 else 0
            above = prior[index]
            upper_left = prior[index - 4] if index >= 4 else 0
            if method == 1:
                row[index] = (row[index] + left) & 255
            elif method == 2:
                row[index] = (row[index] + above) & 255
            elif method == 3:
                row[index] = (row[index] + (left + above) // 2) & 255
            elif method == 4:
                row[index] = (row[index] + paeth(left, above, upper_left)) & 255
        result.extend(row)
        prior = row
    return bytes(result)


def rgba_size(body):
    width, height, depth, color, compression, filtering, interlace = struct.unpack(">IIBBBBB", body)
    assert (depth, color, compression, filtering, interlace) == (8, 6, 0, 0, 0), "Expected ordinary RGBA8"
    return width, height


def read_animated(path):
    size = None
    frame_total = 0
    plays = -1
    order = 0
    frames = []
    for kind, body in chunks(path):
        if kind == b"IHDR":
            size = rgba_size(body)
        elif kind == b"acTL":
            frame_total, plays = struct.unpack(">II", body)
        elif kind == b"fcTL":
            index, width, height, x, y, duration, denominator, dispose, blend = struct.unpack(">IIIIIHHBB", body)
            assert index == order and frame_total > 0, "Missing or out-of-order animation control"
            assert (width, height) == size and (x, y, dispose, blend) == (0, 0, 0, 0), "Expected full-frame source replacement"
            assert denominator == 1000 and duration > 0, "Expected millisecond timing"
            order += 1
            frames.append((duration, []))
        elif kind == b"IDAT":
            assert len(frames) == 1, "Static PNG blocks belong to the first frame"
            frames[0][1].append(body)
        elif kind == b"fdAT":
            index, = struct.unpack_from(">I", body)
            assert index == order and len(frames) > 1, "Missing or out-of-order frame data"
            order += 1
            frames[-1][1].append(body[4:])
    assert len(frames) == frame_total > 0 and size is not None, "Frame count mismatch"
    return size, plays, [duration for duration, _ in frames], [pixels(blocks, *size) for _, blocks in frames]


def read_still(path):
    size = None
    blocks = []
    for kind, body in chunks(path):
        if kind == b"IHDR":
            size = rgba_size(body)
        elif kind == b"IDAT":
            blocks.append(body)
    assert size and blocks, "Missing still picture data"
    return size, pixels(blocks, *size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("animated", type=Path)
    parser.add_argument("--durations", nargs="+", type=int)
    parser.add_argument("--plays", type=int)
    parser.add_argument("--stills", nargs="+", type=Path)
    args = parser.parse_args()
    size, plays, delays, frames = read_animated(args.animated)
    if args.durations is not None:
        assert delays == args.durations, "Unexpected durations"
    if args.plays is not None:
        assert plays == args.plays, "Unexpected loop count"
    if args.stills is not None:
        assert len(frames) == len(args.stills), "Wrong number of still exports"
        for frame, path in zip(frames, args.stills):
            still_size, still = read_still(path)
            assert still_size == size and frame == still, f"Frame differs from {path.name}"
    print(json.dumps({"size": size, "plays": plays, "duration_ms": delays, "distinct_frames": len(set(frames)), "transparent": any(0 in frame[3::4] for frame in frames)}))


if __name__ == "__main__":
    main()
