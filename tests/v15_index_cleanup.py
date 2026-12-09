"""Verify selective cleanup against an isolated mixed index."""

import importlib.util
import json
from pathlib import Path
import tempfile

source = Path(__file__).resolve().parents[1] / "tools/sanitize_verification_index.py"
spec = importlib.util.spec_from_file_location("clean_test_index", source)
cleaner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cleaner)

with tempfile.TemporaryDirectory() as folder:
    build = Path(folder) / "build"
    fixture = build / "pass-10-0123456789" / "external-pieces" / "piece-0001.pixelpiece"
    fixture.parent.mkdir(parents=True)
    fixture.write_bytes(b"controlled fixture")
    personal = Path(folder) / "piece-0001.pixelpiece"
    personal.write_bytes(b"personal fixture")
    mixed = {"version": 1, "items": {
        "test": {"name": "Indexed test piece 0001", "path": str(fixture)},
        "person": {"name": "Indexed test piece 0001", "path": str(personal)},
        "organized": {"name": "Indexed test piece 0001", "path": str(fixture)},
        "uncertain": {"name": "Renamed artwork", "path": str(fixture)}
    }, "projects": [{"items": ["organized"]}], "collections": [], "profiles": [{"name": "Keep"}]}
    original = json.dumps(mixed).encode()
    changed, removed, retained = cleaner.clean(original, build)
    assert [entry["id"] for entry in removed] == ["test"]
    assert retained == ["organized"] and set(changed["items"]) == {"person", "organized", "uncertain"}
    assert changed["projects"] == mixed["projects"] and changed["profiles"] == mixed["profiles"]
    assert fixture.read_bytes() == b"controlled fixture" and personal.read_bytes() == b"personal fixture"
    print("Verified selective index cleanup, organized record protection, and unchanged artwork files.")
