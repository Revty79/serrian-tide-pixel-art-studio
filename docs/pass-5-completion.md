# Pass 5 completion report

Verified on Windows on December 7, 2026. The starting `main` commit was `87dd009e29dc5d9afb5080b71bb57400da451411`. The work adds general-purpose layered creation to the standalone Godot 4.5.2 Compatibility studio. [Published main history](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/)

## What is available

- **Build my picture in layers** lets people start from a blank drawing or use an existing one. The optional plan holds custom steps that can be named, edited, moved, completed, or removed. A step can start an empty layer or become the description for one AI request. The starting-order suggestions are three editable prompts supplied by the studio.
- Drawing actions can send a description, the selected layer, the visible drawing, selected pixels, a guide picture, or separately chosen files to the selected provider. The shared preview accepts generated, imported, and copied pieces. It lets users drag, resize, turn, flip, crop, isolate, or fade a piece before adding it, replacing a layer or selected area with confirmation, or opening it as a separate drawing.
- Box, freehand, and connected-color selections support addition, subtraction, inversion, copy, cut, paste, delete, move, and duplication. Brushes, fill, color adjustment, and compatible AI edits use the same exact pixel mask. A request retains the drawing identity, revision, selected layer, and selection for safe acceptance.
- Editable shape previews add circles and ellipses, polygons, freeform filled shapes, and curved strokes. Both axes support mirrored drawing. The studio can also snap drawing points to four-pixel grid intervals.
- Local adjustments include color replacement and tolerance, brightness, intensity, hue, contrast, color count and palette matching, editable material suggestions, reusable palettes, light and shadow, outlines, background removal, and picture conversion. Background removal supports exact or similar colors, connected areas, manual keep and remove marks, and cleanup. Conversion supports variable pixel detail, alternating pixels for color transitions, and separate output dimensions.
- Layers have thumbnails, an eye button, a lock, visibility strength, duplication, clearing, merging with the layer below, import, export, and copy between drawings. A drawing reference can sit beside or behind the canvas, including for tracing. It saves with the editable project and stays out of exported images.

## Windows desktop walkthroughs

These are developer walkthroughs exercised through the actual Windows desktop app using test-driven pointer input, dialogs, and file commands. They provide implementation evidence. Independent usability testing remains open.

| Walkthrough | Observed result |
| --- | --- |
| **A. Blue Hour Boathouse** | Created the sky, ridges, and river on independent layers. Imported a boathouse, removed the initial green background, flipped and resized it, placed it on its own layer, adjusted the light and contrast, and painted reflections and reeds. The original river layer remained byte-identical after placement. Saved, reopened, and exported the complete scene and one layer. |
| **B. Mara, the Bell Keeper** | Drew an original character and worked on a separate scarf layer. Changed the scarf's top-edge slant and placement. The character layer remained byte-identical. The scarf lock and visibility strength persisted in the saved editable file. |
| **C. The Brass Seed Kettle** | Started from a blank drawing. Used a filled ellipse, freeform spout, polygon lid, curved handle, mirrored strokes, and freehand selection. Tested transform cancellation and added an independent edge-light layer before saving, reopening, and exporting. |
| **D. Lamplight on the Quay** | Generated a copper lantern in the installed SD 1.5 provider. Removed the teal background, resized and placed the lantern in the existing project, and painted on its accepted layer. Hiding that layer revealed the byte-identical starting image. Saved and reopened the editable work and exported both the scene and the lantern layer. |

- Environment stages. [Layer planning](screenshots/pass-5/01-layer-plan.jpg) · [Boathouse placement](screenshots/pass-5/02-place-boathouse.jpg) · [Finished environment](screenshots/pass-5/03-layered-environment.jpg)
- Character stages. [Scarf adjustment](screenshots/pass-5/04-change-character-scarf.jpg) · [Finished character with locked scarf](screenshots/pass-5/05-original-character.jpg)
- Manual stages. [Lighting preview](screenshots/pass-5/06-manual-kettle-lighting.jpg) · [Finished hand-drawn kettle](screenshots/pass-5/07-manual-kettle.jpg)
- Offline stages. [Stable Diffusion result](screenshots/pass-5/08-real-offline-result.jpg) · [Placement at 980 × 685](screenshots/pass-5/09-place-real-offline-piece-compact.jpg) · [Accepted lantern layer](screenshots/pass-5/10-layered-real-offline-piece.jpg)

## Real AI verification

The development PC has an AMD Ryzen 5 5600G, 31.4 GiB of system memory, and a Radeon RX 6600 with 8 GiB of dedicated graphics memory. The existing stable-diffusion.cpp `master-1203-da1c031` and approved Stable Diffusion 1.5 weights were reused. The weights occupy 4,265,146,304 bytes. Package verification, licensing, portability, and the earlier SDXL and CPU measurements are documented in the [Pass 4B report](pass-4b-completion.md).

The external HTTPS control request returned HTTP 200 on the host. The same public-IP request in the Windows AppContainer failed to connect, exit code 7. The isolated runtime token reported zero capabilities for both generations. Both default 512 × 512 outputs used seed 81149 and 20 steps on Vulkan0. A copper lantern prompt and a pink maple leaf prompt produced distinct artwork and distinct file hashes.

| Run | Wall time | Peak process working set |
| --- | ---: | ---: |
| Isolated Vulkan SD 1.5 copper lantern | 25.72 s | 1,130.3 MiB |
| Isolated Vulkan SD 1.5 pink maple leaf | 16.53 s | 1,129.4 MiB |

The network-isolated checks ran `sd-cli.exe` directly. The Godot workflow used its own provider on the ordinary Windows desktop. Full Godot startup in that restricted AppContainer previously failed. The studio remained usable while waiting for the model. Its local run added no API allowance entry, required no key, and made no online-provider request.

In the normal studio, Vulkan0 generated the 512 × 512 lantern in 14.78 seconds at 1,440 × 900 and 14.41 seconds at 980 × 685. The Godot engine reported a 184.3 MiB tracked allocation peak for each desktop walkthrough, including the large-canvas tests. That measure covers tracked Godot allocations. The isolated runtime table reports the separate inference process working set.

The pass verified simulated OpenAI approval, the request builder's irregular PNG mask, shared history, local acceptance, and stale-target rejection. Live OpenAI verification remains pending. The tests used zero API credits.

## Verification commands and results

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b','5') {
    & $godot --headless --path . --script "res://tests/pass_${suite}.gd"
}
& $godot --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& $godot --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
$modelDir = (Resolve-Path 'build\offline-ai-validation\store').Path
foreach ($screen in '1440x900','980x685') {
    & $godot --path . --resolution $screen --script res://tests/pass_5.gd -- --desktop --real --model-dir $modelDir
}
git diff --check
```

The baseline suites passed before changes. The `--real` flag uses packages already present in the separately supplied model directory. The default suite needs no model downloads or key.

| Run | Passed | Failed |
| --- | ---: | ---: |
| Pass 1 headless | 97 | 0 |
| Pass 2 headless | 114 | 0 |
| Pass 3 headless | 65 | 0 |
| Pass 4 headless | 92 | 0 |
| Pass 4B headless | 13 | 0 |
| Pass 5 headless | 101 | 0 |
| Pass 3 Windows desktop, 1,440 × 900 | 74 | 0 |
| Pass 4 Windows desktop, 1,440 × 900, simulated online | 98 | 0 |
| Pass 5 Windows desktop, 1,440 × 900, real offline | 143 | 0 |
| Pass 5 Windows desktop, 980 × 685, real offline | 143 | 0 |

Isolated-generation commands used the same checked package as Pass 4B. The harness records the token, outcome, wall time, and working set and copies the resulting PNGs to the ignored verification directory.

```powershell
$offline = (Resolve-Path 'build\offline-ai-validation').Path
$engine = Join-Path $offline 'vulkan\sd-cli.exe'
$model = Join-Path $offline 'packages\v1-5-pruned-emaonly.safetensors'
curl.exe --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass5-network (Get-Command curl.exe).Source --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass5-lantern $engine --mode img_gen --model $model --prompt 'A single old copper lantern with a bright amber glass flame, isolated on a perfectly flat teal background, crisp hand-pixelled video game prop, centered, full silhouette, no letters' --negative-prompt 'frame, signature, text, watermark' --output '@OUTPUT@\pass5-isolated-lantern.png' --width 512 --height 512 --steps 20 --seed 81149 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
python tests/windows_offline_verification.py pass5-leaf $engine --mode img_gen --model $model --prompt 'A single bright pink maple leaf, isolated on a perfectly flat dark blue background, sharp pixel art edges, full silhouette, no letters' --output '@OUTPUT@\pass5-isolated-leaf.png' --width 512 --height 512 --steps 20 --seed 81149 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

## Resource limits, decisions, and limitations

- Drawing dimensions remain independently adjustable from 1 through 4,096 pixels. A 4,096 × 4,096 painted layer uses 64 MiB. Four such layers reach the existing 256 MiB allocation limit. Undo retains up to 96 MiB and 48 actions. The tests reject a fifth painted layer and a merge whose state would exceed Undo. Selections store a rectangle or a bounded one-bit mask. A 64 × 64 copy from a 4,096 canvas holds 16 KiB of source pixels.
- The 4,096 test painted, copied and placed the compact piece on a second layer in 14–15 ms. Reversing a selection across the full canvas and preparing its visible boundary took 5.0–5.8 seconds while the desktop could still zoom. Sixty-four line edits on a 64 × 64 drawing took 7–9 ms. The two-painted-layer Pass 3 regression saved in 1.30 seconds, reopened in 262 ms, and exported in 772 ms.
- Existing version 1 and 2 projects continue to load. A drawing with a reference image uses version 3 to embed it. Palettes and installed models live in local application data. The drawing format stores the reference pixels, layer properties, and plan where applicable. Test output and weights stay outside Git.
- The implementation keeps the existing raster layer engine. Reshaping slides the top edge and applies pixel-preserving scaling and turns. The plan holds up to 20 steps. The reference workspace holds one independent guide per drawing. The merge action joins the active layer and the one immediately below.
- Pixel conversion and lighting are local image operations. Visual results depend on the picture and the selected settings. A background with several colors can require manual marks and cleanup. The lantern sample retains some surrounding orange glow after teal removal. Stable Diffusion 1.5 uses a solid picture and one starting image for whole-picture reference editing. Selected-area placement and transparency isolation happen locally.
- This pass's new inference verification covers Windows Vulkan on the RX 6600. It adds no new GPU backend compatibility claims. Other AMD cards, NVIDIA, Intel, Windows versions, and GPU or CPU performance on a second computer need separate measurement. Every installation checks its own hardware and models.
- No owner input or new large downloads were needed to complete the implementation. Broader device coverage and independent usability acceptance remain open.
