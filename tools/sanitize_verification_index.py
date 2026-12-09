"""Remove verified automated-test links from an artwork index, preserving artwork files."""

from argparse import ArgumentParser
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import tempfile


PASS_2 = re.compile(r"pass-2-verify-[a-f0-9]{10}/(alder|variation|watch)\.pixelcharacter")
PASS_10 = re.compile(r"pass-10-[a-f0-9]{10}/external-pieces/piece-(\d{4})\.pixelpiece")
PASS_2_TITLES = {"alder": "Alder Scout", "variation": "Alder Scout copy", "watch": "Keep Watch"}


def provenance(row, build):
    if not isinstance(row.get("path"), str):
        return None
    try:
        relative = Path(row["path"]).absolute().relative_to(build).as_posix()
    except ValueError:
        return None
    if match := PASS_2.fullmatch(relative):
        return "Pass 2 Fashion verification" if row.get("name") == PASS_2_TITLES[match[1]] else None
    if match := PASS_10.fullmatch(relative):
        number = int(match[1])
        if number < 650 and row.get("name") == f"Indexed test piece {number:04d}":
            return "Pass 10 index benchmark"
    return None


def clean(index, build):
    data = json.loads(index)
    if data.get("version") != 1 or not isinstance(data.get("items"), dict):
        raise ValueError("Unrecognized artwork index")
    # Leave rows with user organization or revisions in place for owner review.
    groups = json.dumps([data.get("projects", []), data.get("collections", [])])
    removed = []
    retained = []
    for identifier, record in list(data["items"].items()):
        source = provenance(record, build)
        if source and not record.get("revisions") and not record.get("favorite") and json.dumps(identifier) not in groups:
            removed.append({"id": identifier, "source": source, "path": record["path"]})
            del data["items"][identifier]
        elif source:
            retained.append(identifier)
    return data, removed, retained


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--profile", type=Path, required=True)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    profile = args.profile.resolve(strict=True)
    path = profile / "artwork-index" / "artwork.json"
    original = path.read_bytes()
    changed, removed, retained = clean(original, args.repository.resolve(strict=True) / "build")
    summary = {"candidates": len(removed), "retained": len(retained), "kept_index_entries": len(changed["items"])}
    print(json.dumps(summary))
    if not args.apply or not removed:
        return
    receipt = profile / ("index-backup-v15-" + datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ"))
    receipt.mkdir()
    backup = receipt / "artwork.json"
    backup.write_bytes(original)
    digest = hashlib.sha256(original).hexdigest()
    if hashlib.sha256(backup.read_bytes()).hexdigest() != digest:
        raise OSError("The index backup could not be verified.")
    metadata = {"before_sha256": digest, "removed": removed, **summary}
    (receipt / "inventory.json").write_text(json.dumps(metadata, indent=2), encoding="utf8")
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        temporary = Path(handle.name)
        handle.write(json.dumps(changed, ensure_ascii=False).encode("utf8"))
    try:
        if path.read_bytes() != original:
            raise OSError("The artwork index changed. Close the app and inspect the inventory before retrying.")
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)
    print("Verified backup " + str(backup))


if __name__ == "__main__":
    main()
