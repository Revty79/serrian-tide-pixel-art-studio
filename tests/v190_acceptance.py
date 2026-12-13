"""Repeat the 108 normal desktop closes. Run from a clean checkout on Windows.

Needs Python with psutil, the source Godot executable, the extracted portable
folder and a predownloaded CPU runtime ZIP. No downloads or provider requests.
This is separate from headless, real-model and OS input tests.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time

import psutil

ROOT = Path(__file__).resolve().parents[1]
CASES = (
    "startup welcome workspaces saved save discard cancel recovery thumbnail library "
    "conversion online arrived archive installation download playback export practice "
    "guide fitting render rendered capture extended visit-0 visit-9"
).split()
METHODS = ("File", "notification", "controller")
ISSUE = re.compile(r"WARNING:|ERROR:|^FAIL|crashed|still in use|leaked", re.MULTILINE)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(folder, project, engine, scenario, method, size, runtime):
    folder.mkdir()
    script = ROOT / "tests/v190_shutdown.gd"
    log = folder / "app.log"
    output = folder / "stdout.txt"
    command = [
        engine, "--path", project, "--resolution", size, "--log-file", log,
        "--script", "res://tests/v190_shutdown.gd" if project == ROOT else script,
        "--", "--testing-profile", "--artwork-home", folder / "home",
        "--scenario", scenario, "--method", method,
        "--sleeper", sys.executable, "--package", runtime,
    ]
    children = set()
    start = time.monotonic()
    with output.open("wb") as stream:
        proc = psutil.Popen(command, cwd=project, stdout=stream, stderr=subprocess.STDOUT)
        while proc.poll() is None and time.monotonic() - start < 420:
            try:
                children.update(proc.children(recursive=True))
            except psutil.NoSuchProcess:
                break
            time.sleep(0.12)
    code = proc.poll()
    lines = set()
    for path in (output, log):
        if path.is_file():
            lines.update(path.read_text(encoding="utf-8", errors="replace").splitlines())
    errors = sorted(line for line in lines if ISSUE.search(line))
    passes = sorted(line for line in lines if line.startswith("V190 EXIT PASS checks="))
    left = sorted(child.pid for child in children if child.is_running())
    result = dict(
        application="source" if project == ROOT else "portable", scenario=scenario,
        size=size, method=method, exit=code, timeout=code is None,
        crash=code is not None and code >= 0x80000000, warnings=errors,
        children=len(children), remaining=left, results=passes,
        seconds=round(time.monotonic() - start, 2),
    )
    (folder / "result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(folder.name, code, passes, errors, left, flush=True)
    if code is None:
        raise SystemExit(f"Timeout. Inspect the still-running process {proc.pid}.")
    return code == 0 and bool(passes) and not errors and not left


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--portable", type=Path, required=True)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--reports", type=Path, required=True, help="A new directory")
    parser.add_argument("--package-commit", required=True)
    args = parser.parse_args()
    portable, runtime, reports = (p.resolve() for p in (args.portable, args.runtime, args.reports))
    godot = ROOT / ".tools/Godot_v4.5.2-stable_win64.exe"
    exe = portable / "Pixel Art Studio.exe"
    pck = exe.with_suffix(".pck")
    if sys.platform != "win32" or Path(sys.executable).name.lower() != "python.exe":
        parser.error("Run with python.exe on Windows")
    if any(not f.is_file() for f in (godot, exe, pck, runtime)):
        parser.error("Check the editor, portable files and runtime archive")
    reports.mkdir(parents=True)
    meta = {
        "version": re.search(r'config/version="([^"]+)', (ROOT / "project.godot").read_text())[1],
        "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "package_commit": args.package_commit,
        "sha256": {f.name: digest(f) for f in (godot, exe, pck, runtime)},
    }
    (reports / "inputs.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    def exercise(build):
        tag, project, engine = build
        failures = 0
        for size in ("1440x900", "980x685"):
            for i, scenario in enumerate(CASES):
                folder = reports / f"{tag}-{i:02d}-{scenario}-{size}"
                failures += not verify(folder, project, engine, scenario, METHODS[i % 3], size, runtime)
        return failures

    with ThreadPoolExecutor(max_workers=2) as pool:
        failures = sum(pool.map(exercise, (("src", ROOT, godot), ("pkg", portable, exe))))
    return int(failures != 0)


if __name__ == "__main__":
    sys.exit(main())

