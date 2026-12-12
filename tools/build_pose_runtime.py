"""Prepare the optional Windows CPU pose reader from pinned publisher files."""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
from urllib.request import urlopen
from zipfile import ZipFile


HERE = Path(__file__).resolve().parent
PYTHON = (
    "https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip",
    "4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3",
)
MODEL = (
    "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task",
    "59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a",
)


def verified(path, url, digest):
    def valid():
        if not path.is_file():
            return False
        with path.open("rb") as data:
            return hashlib.file_digest(data, "sha256").hexdigest() == digest

    if not valid():
        temporary = path.with_suffix(".partial")
        with urlopen(url, timeout=90) as response, temporary.open("wb") as output:
            shutil.copyfileobj(response, output)
        temporary.replace(path)
    if not valid():
        raise ValueError(f"{path.name} does not match its pinned SHA-256")
    return path


def extract(path, destination):
    with ZipFile(path) as archive:
        for item in archive.infolist():
            target = (destination / item.filename).resolve()
            if not target.is_relative_to(destination.resolve()):
                raise ValueError(f"Invalid path in {path.name}")
            if item.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(item) as source, target.open("wb") as output:
                    shutil.copyfileobj(source, output)


def build(cache, destination):
    cache.mkdir(parents=True, exist_ok=True)
    wheels = cache / "wheels"
    wheels.mkdir(exist_ok=True)
    destination.mkdir(parents=True, exist_ok=False)
    extract(verified(cache / PYTHON[0].split("/")[-1], *PYTHON), destination)
    site = destination / "packages"
    (destination / "python312._pth").write_text("python312.zip\n.\npackages\n", encoding="ascii")
    for line in (HERE / "pose_runtime.lock").read_text(encoding="utf-8").splitlines():
        name, digest = line.split()
        wheel = wheels / name
        project, version, *_ = name.split("-")
        if not wheel.exists():
            with urlopen(f"https://pypi.org/pypi/{project}/{version}/json", timeout=40) as response:
                metadata = json.load(response)
            url = next(row["url"] for row in metadata["urls"] if row["filename"] == name)
        else:
            url = f"https://files.pythonhosted.org/packages/{name}"
            with wheel.open("rb") as data:
                if hashlib.file_digest(data, "sha256").hexdigest() != digest:
                    raise ValueError(f"{name} does not match its pinned SHA-256")
        extract(verified(wheel, url, digest), site)
    shutil.copy2(verified(cache / MODEL[0].split("/")[-1], *MODEL), destination)
    shutil.copy2(HERE / "pose_reference.py", destination)
    shutil.copy2(HERE / "pose_runtime.lock", destination)
    print(destination.resolve())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    build(args.cache, args.destination)
