# Pass 4B offline AI report

Pass 4B adds local image generation to the shared Create Artwork workspace on Windows x64. Local models and processing packages are installed outside Git. The drawing editor, existing project files, local pixel conversion, and optional OpenAI provider remain available.

## Use offline AI on another computer

On each Windows PC, open **Create Artwork → Offline AI**. The studio checks the processor, system memory, graphics software, dedicated graphics memory where Windows reports it, and free storage on that computer. Start with Stable Diffusion 1.5, choose a suitable processing option, and make a test picture. The processor option is available for PCs without a suitable graphics card. It can take substantially longer to produce a picture.

**Download and install** lists the packages and model license before downloading. **Install from a file** accepts either of the exact publisher packages for the chosen model and processing option and checks its size and SHA-256 before using it. This lets someone download a package once and transfer it to a second machine without a network at installation time. Downloaded and installed model files are separate from saved drawings and exports. A normal Windows installation uses the current user's Pixel Art Studio data directory. [Approved releases](https://github.com/leejet/stable-diffusion.cpp/releases/tag/master-1203-da1c031)

After installation, the studio starts the verified local runtime with explicitly selected local weights. It sends no pictures or requests to OpenAI. It keeps the editor responsive while the model runs and supports cancellation. Completed images use the same before-and-after review, history, new drawings, layers, pixel editing, saved projects, and PNG export as other results.

For a generated picture with smoother edges or more colors than you wanted, **Convert result to pixel art** opens an optional local preview. **More choices** accepts details you want the model to avoid. Whole-picture editing can make a gentler change or allow a larger reinterpretation.

## Engine and model decisions

| Option | Decision and reason |
| --- | --- |
| stable-diffusion.cpp | Owner-approved Windows engine. Its official binaries support Vulkan and a separate CPU build. The studio uses its standalone local image command and packages only the required executable, libraries, and notices from the download. [Engine and backends](https://github.com/leejet/stable-diffusion.cpp) |
| ComfyUI | Reviewed as an alternative. Its workflow graph and broader ecosystem can help with more advanced workflows. The first release uses the approved standalone runtime and avoids a separate Python and model-serving setup. [ComfyUI](https://github.com/Comfy-Org/ComfyUI) |
| Stable Diffusion 1.5 | The initial lightweight package uses the known v1.5 checkpoint in SafeTensors format. Its ordinary native output is close to 512 pixels per side. The studio offers square, landscape, and portrait generation. [Checkpoint and model card](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-v1-5) |
| Stable Diffusion XL | The optional higher-detail package uses a compact Q4 GGUF conversion of SDXL Base 1.0 with its earlier VAE. It uses larger native generation sizes and needs more working memory. The smaller weight file reduces storage and download needs. [Official SDXL checkpoint](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0) · [Pinned GGUF conversion](https://huggingface.co/kostakoff/stable-diffusion-xl-base-1.0-GGUF/tree/ca58fb3aced770f3dffddabf01725b29207305ef) |
| FLUX.2 Klein 4B and Z-Image Turbo | Reviewed as newer candidates. Keep their larger and different encoder, memory, and packaging requirements for a later integration. The shared provider interface does not require changing the editor to add them. [Klein 4B](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) · [Z-Image Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo) |

The runtime uses the MIT license and includes third-party notices in its package. The studio downloads and verifies the publisher's archive and preserves its notices. Stable Diffusion 1.5 uses CreativeML Open RAIL-M and SDXL uses CreativeML Open RAIL++-M. Those licenses include use restrictions and redistribution obligations. Their terms do not categorically prohibit commercial use. Read the applicable license before distributing weights or a derivative. This repository distributes no executables or weights. Specialized pixel-art model extensions are optional future additions. [Runtime license](https://github.com/leejet/stable-diffusion.cpp/blob/master/LICENSE) · [SD 1.5 license](https://huggingface.co/spaces/CompVis/stable-diffusion-license) · [SDXL license](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/462165984030d82259a11f4367a4eed129e94a7b/LICENSE.md)

The model and runtime paths are resolved from the current user's data directory. The adapter explicitly selects a local graphics device or the processor. Vulkan is the initial cross-vendor GPU route. Upstream also supports other backends. A detected driver is an indication to try the test rather than proof that a particular GPU and model work together.

## Network isolation verification

The Windows verification uses a fresh AppContainer with **zero capabilities**. The harness verifies the process token before the run and grants access only to the test package directory. A normal HTTPS request to `example.com` worked outside the container. The same request inside the container failed at DNS. A second probe with the same public IP supplied directly also failed to connect, establishing that the test could not use outside networking even with DNS bypassed. Host networking stayed enabled for unrelated applications. The Vulkan device listing inside the container still found the Radeon RX 6600 and the integrated AMD adapter. [Windows AppContainer network capabilities](https://learn.microsoft.com/en-us/windows/win32/secauthz/implementing-an-appcontainer)

The standalone runtime produced a real 512 × 512 landscape with Stable Diffusion 1.5 in the network-blocked container. The development computer uses Windows 11 Home x64, an AMD Ryzen 5 5600G, 31.37 GiB of installed memory, and an AMD Radeon RX 6600 with 7.98 GiB of dedicated graphics memory. This establishes AMD Vulkan on that hardware and driver. Other GPU vendors, integrated GPU inference, ARM Windows, and other operating systems require their own verification.

The network-blocking checks ran the inference executable directly. Godot's console build crashed during startup when launched under the same AppContainer restrictions. The in-app generation, response handling, editing, and save workflow were tested separately in the ordinary Windows desktop studio.

## Stable Diffusion 1.5 observations

| Network-blocked runtime test | Wall time | Peak sampled process working set |
| --- | ---: | ---: |
| Windmill landscape, 512 × 512, 20 steps, Radeon RX 6600 Vulkan | 22.45 seconds | 1,213.9 MiB |
| Spacecraft, 512 × 512, 20 steps, same seed and Vulkan device | 16.88 seconds | 1,213.7 MiB |
| 512 × 512, 12 steps, Ryzen 5 5600G CPU, six threads | 169.06 seconds | 2,763.7 MiB |

The timings include model loading and PNG output. The Vulkan log reported 2,155.33 MB of denoising weights and 1,114.80 MB of denoising compute buffers on the Radeon. Its image decoding buffer reached 1,984.00 MB in a separate phase. These numbers are runtime allocation reports for those phases. The process working set measures Windows system memory. The GPU and processor runs used different step counts.

The model download is 4,265,146,304 bytes. The Vulkan and processor archives are 32,527,297 and 20,493,419 bytes. Their installed processing files occupied 92,370,138 bytes and 51,122,394 bytes respectively. The verified installer preserves the runtime notices and stores the files with the studio's local model packages.

In the Windows studio, the Vulkan walkthrough produced the landscape and spacecraft in 14.35 and 14.32 seconds. A whole-picture edit took 9.44 seconds. The processor-only application run generated the landscape in 144.51 seconds. The tests used the drawing workspace while generation ran, then accepted and painted the result in the editor before saving, reopening, and exporting it. Cancelling a running local process preserved the drawing and the preceding result.

| Windows studio walkthrough | Evidence |
| --- | --- |
| Hardware and installed model management | [Offline AI setup](screenshots/pass-4b/01-offline-setup.jpg) |
| First real SD 1.5 subject | [Windmill landscape](screenshots/pass-4b/02-offline-landscape.jpg) |
| Second real SD 1.5 subject | [Spacecraft](screenshots/pass-4b/03-offline-spacecraft.jpg) |
| Accepted artwork in the manual editor | [Editable drawing](screenshots/pass-4b/04-offline-drawing.jpg) |
| Original compared with a local whole-picture edit | [Reference edit](screenshots/pass-4b/05-offline-reference.jpg) |
| A transferred runtime installed at the smaller window size | [Verified runtime transfer](screenshots/pass-4b/06-transferred-runtime.jpg) |

The spacecraft and landscape differ even with the same seed. The reference edit kept much of the composition and changed the windmill. The fields stayed mostly yellow and the sky stayed blue in the requested green sunset. The model sometimes produced smooth textures or mark-like artifacts in a pixel-art request. The app preserves the raw image and offers manual edits and an optional local conversion preview. The initial offline models produce a solid image layer. Dedicated style-reference matching and AI masks remain available through the online provider.

## Stable Diffusion XL observations

The compact SDXL checkpoint is 2,709,379,488 bytes and uses the same installed runtime. In the network-blocked container, the Vulkan backend produced a 1,024 × 1,024 village inn in 89.39 seconds at 20 steps. The process's peak sampled working set was 488.1 MiB of Windows system memory. The runtime logged 1,849.31 MB of denoising weights and a 983.97 MB denoising compute buffer on the GPU. Tiled decoding used a 480.00 MB VRAM compute buffer. GPU inference was verified on this Radeon only. The sample retains the rendered pixels and omits metadata containing machine-local paths. [Actual isolated SDXL output](screenshots/pass-4b/07-isolated-sdxl-inn.png)

An isolated SDXL landscape run produced a PNG verified at 1,152 × 896. It took 52.79 seconds at 12 steps, with a sampled peak process working set of 522.6 MiB.

In the studio, SDXL produced the landscape and spacecraft at 1,024 × 1,024 in 86.69 and 86.47 seconds. The whole-picture reference edit took 50.90 seconds. The desktop test also exercised cancellation, manual editing, saving and reopening an editable result, and exporting it. GPU inference with SDXL was verified on this development computer. The processor-only verification used Stable Diffusion 1.5. [SDXL reference edit in the studio](screenshots/pass-4b/08-sdxl-reference.jpg)

## Run the checks

The ordinary suites need no installed model or API key. The real suites take verified publisher package files from an ignored development folder. The offline installation dialog is the normal installation route for users and requires no Python or command line. The Python harness is for reproducing the Windows network isolation check.

The startup check exited successfully. The headless suites passed 97, 114, 65, 92, and 13 checks for Passes 1, 2, 3, 4, and 4B respectively. The earlier Windows walkthroughs passed 74 checks for Pass 3 and 98 for Pass 4. The Windows Stable Diffusion 1.5 Vulkan walkthrough passed 36 checks, and its separate processor run passed 21. The SDXL Vulkan walkthrough passed 37. Installing and removing a transferred Vulkan runtime passed 21 desktop checks at 980 × 685. The built-in runtime download test passed 15, including checksum validation and cancellation of the next package transfer. The large model files were obtained separately and installed through the studio's checksum-verified import path.

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b') { & $godot --headless --path . --script "res://tests/pass_${suite}.gd" --quit-after 20000 }
& $godot --headless --path . --script res://tests/pass_4b.gd -- --runtime-download-only
$root = (Resolve-Path 'build/offline-ai-validation').Path
$packages = Join-Path $root 'packages'
$runtime = Join-Path $packages 'sd-master-da1c031-bin-win-vulkan-x64.zip'
& $godot --path . --resolution 980x685 --script res://tests/pass_4b.gd --quit-after 3000 -- --desktop --verify-runtime-file $runtime
& $godot --path . --resolution 1440x900 --script res://tests/pass_4b.gd -- --desktop --real --model-dir (Join-Path $root 'store') --install-from $packages
& $godot --headless --path . --script res://tests/pass_4b.gd -- --real --model-dir (Join-Path $root 'cpu-store') --install-from $packages --backend cpu --one-picture
& $godot --path . --resolution 1440x900 --script res://tests/pass_4b.gd -- --desktop --real --model sdxl --model-dir (Join-Path $root 'store') --install-from $packages
```

For the isolated runtime tests, use `tests/windows_offline_verification.py`. It runs the specified command in a fresh AppContainer and replaces `@OUTPUT@` in the arguments with a writable sandbox path. It copies PNG results and saves each receipt log under `build/offline-ai-validation/isolated`.

```powershell
$engine = Join-Path $root 'vulkan/sd-cli.exe'
$weights = Join-Path $packages 'v1-5-pruned-emaonly.safetensors'
python tests/windows_offline_verification.py sd15-vulkan-landscape $engine --mode img_gen --model $weights --prompt 'Pixel art landscape, a little windmill among golden fields under a blue sky, crisp clean color areas, pixel game artwork' --output '@OUTPUT@\isolated-landscape.png' --width 512 --height 512 --steps 20 --seed 841991 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
python tests/windows_offline_verification.py sd15-vulkan-spacecraft $engine --mode img_gen --model $weights --prompt 'Pixel art illustration of a red and cream retro spaceship with wing fins flying past Saturn, deep indigo sky, colorful game artwork' --negative-prompt 'watermark, signature, logo, frame, pixel text' --output '@OUTPUT@\isolated-spacecraft.png' --width 512 --height 512 --steps 20 --seed 841991 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
$engine = Join-Path $root 'cpu/sd-cli.exe'
python tests/windows_offline_verification.py sd15-cpu-landscape $engine --mode img_gen --model $weights --prompt 'Pixel art landscape of a little windmill among golden fields under a blue sky' --output '@OUTPUT@\isolated-cpu.png' --width 512 --height 512 --steps 12 --seed 841991 --sampling-method euler_a --backend cpu --threads 6 --log-level verbose
$engine = Join-Path $root 'vulkan/sd-cli.exe'
$weights = Join-Path $packages 'sd_xl_base_1.0_0_Q4_0.gguf'
python tests/windows_offline_verification.py sdxl-vulkan-detailed $engine --mode img_gen --model $weights --prompt 'Detailed hand-pixelled isometric game art of a timber-framed village inn at blue hour, amber windows, wet cobblestones, flower boxes and layered rooftops, deliberate color palette, sharp pixel clusters' --negative-prompt 'watermark, signature, frame, logo' --output '@OUTPUT@\isolated-sdxl.png' --width 1024 --height 1024 --steps 20 --seed 17429 --sampling-method euler_a --backend vulkan0 --threads 6 --flash-attn 'off,diffusion=on' --vae-tiling --max-vram 6 --log-level verbose
python tests/windows_offline_verification.py sdxl-vulkan-rectangle $engine --mode img_gen --model $weights --prompt 'Pixel art harbor with several lanterns under a blue evening sky' --output '@OUTPUT@\isolated-sdxl-rectangle.png' --width 1152 --height 896 --steps 12 --seed 404 --sampling-method euler_a --backend vulkan0 --threads 6 --flash-attn 'off,diffusion=on' --vae-tiling --max-vram 6
```
