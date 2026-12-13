"""Explicit real offline tests on an isolated, preinstalled developer store."""
import hashlib
import subprocess
import sys
import zipfile
from pathlib import Path

BASE = Path("build/offline-ai-validation").resolve()
DEST = Path("build/v181/model-checks").resolve()
MODELS = {
    "sd15": ("v1-5-pruned-emaonly.safetensors",
             "6ce0161689b3853acaa03779ec93eafe75a02f4ced659bee03f50797806fa2fa"),
    "sdxl": ("sd_xl_base_1.0_0_Q4_0.gguf",
             "1f64d77cbd8aee3ee1a0ae6e58ea64ba39308721150f38cfaa5ee57e9d4fd106"),
}
RUNTIMES = {
    "cpu": "7f19e922fc5d0648b80db506397c6652e36d4eb1bef9564dc43fa270799d0827",
    "vulkan": "01146642e16092308ac55cb1a34bd214ac177c4ec44d40023c605eea8bb4b36f",
}
PROMPTS = {
    "person": "Detailed pixel art, full body standing adult female courier wearing teal jacket, loose brown trousers, leather boots and red scarf, side view, simple light gray background, game sprite, clean crisp edges",
    "edit": "Pixel art standing adult courier in a vivid blue jacket with yellow scarf, simple background",
    "part": "A single embroidered leather brown boot, side view, video game equipment icon, detailed pixel art, plain white background",
    "hand": "Single left forearm and hand of an adult courier, brown leather glove and teal cuff, side view detailed pixel art sprite component, isolated on light gray",
    "study": "Adult dancer standing balanced, fitted cobalt long sleeve top and black leggings, full body figure study, realistic human anatomy, plain neutral studio",
}


def verify(path, expected):
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != expected:
            raise ValueError(f"Checksum mismatch in {path.name}")


def verified_paths():
    paths = {}
    for model, (filename, digest) in MODELS.items():
        path = BASE / "store/models" / filename
        verify(path, digest)
        paths[model] = path
        print(model, "verified", path.stat().st_size, flush=True)
    for backend, digest in RUNTIMES.items():
        archive = BASE / f"packages/sd-master-da1c031-bin-win-{backend}-x64.zip"
        verify(archive, digest)
        store = "cpu-store" if backend == "cpu" else "store"
        installed = BASE / store / f"runtime/master-1203-da1c031-{backend}"
        with zipfile.ZipFile(archive) as package:
            for path in installed.iterdir():
                if path.suffix.lower() in (".dll", ".exe") and path.read_bytes() != package.read(path.name):
                    raise ValueError(f"Installed binary mismatch in {path.name}")
        print(backend, "verified", sum(p.stat().st_size for p in installed.iterdir()), flush=True)
        paths[backend] = installed / "sd-cli.exe"
    return paths


def run(spec, paths):
    model, device, kind = spec.split("-")
    if model not in MODELS or device not in ("cpu", "vulkan0", "vulkan1") or kind not in PROMPTS:
        raise ValueError("Choose a supported model, device and example.")
    tag = "v181-" + spec
    size = "512" if model == "sd15" else "1024"
    runtime = paths["cpu" if device == "cpu" else "vulkan"]
    args = [
        sys.executable, "-B", "tests/windows_offline_verification.py", tag, str(runtime),
        "--mode", "img_gen", "--model", str(paths[model]), "--prompt", PROMPTS[kind],
        "--output", f"@OUTPUT@/{tag}.png", "--width", size, "--height", size, "--steps", "12",
        "--seed", "841991", "--sampling-method", "euler_a", "--cfg-scale", "7",
        "--backend", device, "--threads", "6", "--log-level", "verbose",
    ]
    if model == "sdxl":
        args.extend(["--flash-attn", "off,diffusion=on", "--vae-tiling", "--max-vram", "6"])
    if kind == "edit":
        source = BASE / "isolated" / f"v181-{model}-vulkan0-person.png"
        if not source.is_file():
            raise ValueError("Run the dedicated graphics courier example first.")
        args.extend(["--init-img", str(source), "--strength", "0.55"])
    print("starting", tag, flush=True)
    result = subprocess.run(args, capture_output=True, timeout=1000)
    record = " ".join([tag, str(result.returncode), result.stdout.decode(errors="replace")[-320:],
                       result.stderr.decode(errors="replace")[-330:]])
    with (DEST / "result").open("a", encoding="utf8") as log:
        print(record, file=log)
    print(record, flush=True)
    result.check_returncode()


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    verified = verified_paths()
    for example in sys.argv[1:]:
        run(example, verified)
