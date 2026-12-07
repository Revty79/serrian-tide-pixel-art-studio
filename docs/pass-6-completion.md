# Pass 6 completion report

Verified on Windows on December 7, 2026. The published Pass 5 baseline was `9800f7c4c86351de25819ba2c08baab0c6953452`. Pass 6 adds reusable artwork and independent assembly to the standalone Godot 4.5.2 Compatibility V1 prototype. [Published main history](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/)

## Reusable artwork and assembly

- Save a drawing, layer, set of layers, or exact selection as an editable piece. Crop empty margins optionally. Work from hand-drawn shapes, PNG or JPEG imports, generated artwork, or existing editable projects. Extracted pieces retain the original pixels and partial transparency. AI variants create their own artwork and take the shared preview, isolation, editing, and save path.
- Browse the local library by thumbnail, name, tags, category, collection, favorites, or recent use. All names and groupings are user-defined. Open a piece to edit its pixels or make a separate version. Save a portable editable file or a finished PNG. Removing a library entry moves its source to the local Removed folder.
- Preview placement into an existing drawing or a new drawing. Drag to move or resize. Use independent dimensions, turning, flipping, opacity, optional four-pixel snapping, and shared color adjustments. Reorder, hide, copy, and remove a placed piece as a group. Its layers are still individually editable. The placement and subsequent group actions participate in Undo and Redo.
- Name connections by clicking the preview. Record optional connection directions, fit notes, viewpoint, rotation point, and default placement. Matching labels make it easier to find pairs. Users choose whether to align the marked locations or line up their directions, and can adjust the result by hand. Physical dimensions and units are saved as notes. They have no effect on pixels or export size.
- Use **Dress my own character** in Fashion Studio to start with an original saved body. Choose artwork from any library category, align it, and make an independent character variation. The demo character editor and earlier `.pixelcharacter` format remain available.

## Portability and revision behavior

`.pixelpiece`, `.pixelassembly`, and drawings with placed pieces use the streamed Pixel Art Studio version 4 format. The `PIXART4` signature precedes a bounded UTF-8 JSON header and length-prefixed PNG data. The header describes the drawing size, editable fields, layer offsets, visibility, and the saved connection and placement metadata. A guide image, when present, is another PNG record. The loader validates format, dimensions, and bounded image lengths before decoding and keeps the existing resource budgets. Versions 1, 2, and 3 still open through the same editor.

Every library piece has a stable ID and revision. Updating a saved piece advances that revision. A placed piece owns its pixels, records the source ID and revision, and keeps working even when the source is deleted or transferred separately. An explicit **Update from the library** previews the newer artwork and asks for approval before changing the selected copy. A local variation has a fresh ID. Importing a second file with an existing ID offers to keep it as a separate copy. The portability check used a fresh library directory and a standalone assembly file.

Portable files carry artwork and optional notes. Each computer manages its own library, favorites, recent use, runtime, model files, and API connection. Installation details and license references remain in the [Pass 4B report](pass-4b-completion.md).

## Windows developer walkthroughs

| Walkthrough | Observed workflow |
| --- | --- |
| **A. Iona of Bracken Vale** | Drew an original body, added named crown, collar, and grip points, and saved independent hair, coat, and staff pieces. In Fashion Studio, connected the pieces, saved and reopened the assembled character, exported it, and changed a variation without changing the original. |
| **B. Tidewatch Hall and the Ferry Annex** | Created a wall, roof, door, window, and decorative crest. Connected the roof and door, saved the hall as reusable assembled artwork, and reused the pieces in a separate building. |
| **C. Silver Sedge Pool and North Reach** | Created layered cypress, shale, and sedge artwork. Placed independent copies, resized and recolored a cypress, exported the whole landscape and a single component, and reused the pieces in a separate landscape. |
| **D. Midnight Conservatory** | Generated an alien potted plant from a written description. Isolated the subject, made a manual pixel change, saved it as reusable artwork, reopened and edited the source, and saved an independent version. Placing the stored piece used the existing pixels and left the original artwork beneath it intact. |
| **E. Tidewatch Hall transfer and update** | Exported a component and assembly, loaded the exported piece into an isolated library, and opened the self-contained assembly. After changing the source, confirmed that the old assembly still matched its original pixels. Previewed and approved an update and exercised Undo and Redo. Reopened the earlier assembly after deleting its source from the main test library. |

These walkthroughs ran in the actual Godot desktop app. Test code drove the editor, pointer controls, prompts, and file choosers. They are developer verification. Independent usability testing remains open.

- Character stages. [Marking connections](screenshots/pass-6/00-mark-original-body.jpg) · [Aligning the hair](screenshots/pass-6/02-connect-hair.jpg) · [Finished outfit](screenshots/pass-6/03-original-fashioned-character.jpg)
- Building stages. [Aligning the roof](screenshots/pass-6/04-connect-building-roof.jpg) · [Tidewatch Hall](screenshots/pass-6/05-tidewatch-hall.jpg) · [Ferry Annex](screenshots/pass-6/06-ferry-annex.jpg)
- Landscapes. [Silver Sedge Pool](screenshots/pass-6/07-sedge-pool.jpg) · [North Reach](screenshots/pass-6/08-north-reach.jpg)
- Portable artwork. [Previewing a source update](screenshots/pass-6/09-preview-library-update.jpg) · [Editable assembly](screenshots/pass-6/10-portable-assembly.jpg) · [Reusable artwork library](screenshots/pass-6/14-library.jpg)
- Offline stages. [Generated plant](screenshots/pass-6/11-real-offline-source.jpg) · [Background isolation](screenshots/pass-6/12-isolate-generated-piece.jpg) · [Isolation at 980 × 685](screenshots/pass-6/12-isolate-generated-piece-compact.jpg) · [Plant placed in the conservatory](screenshots/pass-6/13-offline-piece-in-drawing.jpg)

## Real offline AI

The PC used an AMD Ryzen 5 5600G, 31.4 GiB system RAM, and an AMD Radeon RX 6600 with 8 GiB dedicated graphics memory. This pass reused the approved stable-diffusion.cpp Vulkan runtime `master-1203-da1c031` and the installed Stable Diffusion 1.5 weights. The 512 × 512 alien-plant prompt used seed 49177 and 20 steps.

The Windows AppContainer harness verified zero token capabilities. The external HTTPS probe returned HTTP 200 on the host and failed with exit code 7 inside the container. The isolated `sd-cli.exe` process generated a new PNG in **18.56 seconds** and reached **1,129.7 MiB peak process working set**. Its output SHA-256 begins `c4106f1af8e5dc7d`. The inference command ran under isolation separately from the desktop app.

Using the same installed provider, the ordinary Windows desktop workflow generated the plant in **14.65 seconds** at 1,440 × 900 and **14.33 seconds** at 980 × 685. Godot's tracked allocation peaks for the complete Pass 6 walkthroughs were 90.6 MiB and 82.4 MiB respectively. These measurements cover the app's tracked allocations. The earlier working-set figure measures the separate inference process.

Online verification used a simulated response. It checked per-request approval and kept the offline choice independent. No live OpenAI request was sent or credits used.

## Commands

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b','5','6') {
    & $godot --headless --path . --script "res://tests/pass_${suite}.gd"
}
$modelDir = (Resolve-Path 'build\offline-ai-validation\store').Path
foreach ($screen in '1440x900','980x685') {
    & $godot --path . --resolution $screen --script res://tests/pass_6.gd --quit-after 30000 -- --desktop --real --model-dir $modelDir
}
& $godot --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& $godot --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
git diff --check
```

```powershell
$offline = (Resolve-Path 'build\offline-ai-validation').Path
$engine = Join-Path $offline 'vulkan\sd-cli.exe'
$model = Join-Path $offline 'packages\v1-5-pruned-emaonly.safetensors'
curl.exe --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass6-network (Get-Command curl.exe).Source --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass6-alien-plant $engine --mode img_gen --model $model --prompt 'Single alien plant game sprite, one coral-pink blossom and three dark emerald leaves in a small ochre clay pot, centered, entire object, chunky crisp pixel art, plain light blue background, no ground shadow or text' --negative-prompt 'signature, text, watermark, extra objects' --output '@OUTPUT@\pass6-isolated-alien-plant.png' --width 512 --height 512 --steps 20 --seed 49177 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

## Results and measurements

| Run | Passed | Failed |
| --- | ---: | ---: |
| Pass 1 headless | 97 | 0 |
| Pass 2 headless | 114 | 0 |
| Pass 3 headless | 65 | 0 |
| Pass 4 headless | 92 | 0 |
| Pass 4B headless | 13 | 0 |
| Pass 5 headless | 101 | 0 |
| Pass 6 headless | 216 | 0 |
| Pass 3 Windows desktop | 74 | 0 |
| Pass 4 Windows desktop with simulated provider | 98 | 0 |
| Pass 6 Windows desktop at 1,440 × 900 with real offline AI | 277 | 0 |
| Pass 6 Windows desktop at 980 × 685 with real offline AI | 277 | 0 |

On the 4,096 × 4,096 test canvas the two-layer placed ornament used **1,360 bytes of painted pixel storage**. Placement, Undo, Redo, save, and reopen took 9–12 ms together in the final runs. A stroke on a 48 × 40 placed layer and its Undo and Redo took 0–1 ms as measured in milliseconds. Headless Pass 6 peaked at 70.8 MiB of tracked Godot allocations.

## Limits and implementation choices

- The library supports up to 512 saved items. Browsing loads a page of small thumbnails. The editor retains the existing 32-layer entries, 256 MiB painted-buffer allowance, and 96 MiB Undo budget. Copies embed editable pixels to keep projects independent. Compact storage saves room until an operation needs to expand a layer for ordinary painting.
- A piece holds up to 16 named connections. Assembly coordinates are in pixels. Intended physical size and fit compatibility are optional user-supplied notes. Point alignment positions the selected connection. Proportion, silhouette, lighting, and viewpoint remain manual editing choices.
- Placement is dragged within the drawing preview. When an assembly is placed into another drawing, it arrives as one independently editable group containing its layers. The source assembly keeps its original piece relationships. Bulk collection management, live links, and cross-machine synchronization are outside the V1 Pass 6 workflow.
- Background removal still depends on the colors in the generated or imported image. Details hidden by other parts of a flattened image may require an independent drawing or an explicitly requested AI version. Heavily rotated or expanded artwork remains subject to the memory and canvas limits.
- The portability check used independent files and a fresh test library on the development PC. A second physical machine and additional GPU backends remain unverified in Pass 6. Full production usability review remains an owner milestone after the ten development passes.
