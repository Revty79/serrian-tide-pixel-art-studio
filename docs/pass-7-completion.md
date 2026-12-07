# Pass 7 completion report

Verified on Windows on December 7, 2026. The starting point was published Pass 6 commit `36e10c5dd68eb0065af1fa10451b2d9b0c5e9490`. Pass 7 delivers Animation Studio for the standalone Godot 4.5.2 Compatibility prototype. All example artwork in this report was created or generated during the documented developer walkthroughs. [Published main history](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/)

## Animation tools

- Start from a blank project, the current drawing, a selection of layers, a saved drawing or character, a reusable component or assembly, an imported picture or sheet, or a result from Create Artwork. The animation owns its editable artwork.
- Name movements and viewing directions, change their order, and make independent copies. The timeline shows thumbnail pictures and durations. It supports selection of several pictures, adding, inserting, duplicating, copying, pasting, reordering, and removal with confirmation. Play forward or backward, loop or play once, and choose how quickly to preview.
- Open an individual frame in the shared drawing editor to use its shapes, pixel tools, layers, selections, transformations, colors, lighting, background isolation, and references. The animation keeps the frame when you choose **Keep frame edits**. Batch controls apply color replacement, positioning, or copied pixels across selected frames.
- Animate an artwork piece by position, rotation point, independent width and height, flips, drawing order, opacity, and visibility. A piece can follow another piece with cycle checking. Important poses support steady motion, ease in, ease out, eased starts and finishes, and holding until the next pose. **Make editable pictures** turns the displayed poses into independent raster frames. Equipment can be hidden or replaced across a movement with a preview.
- **Compare** shows previous and following frames with adjustable visibility, a baseline and point of reference, and a frame reference picture when one is saved. Shared color codes can supply swatches in the drawing editor. View zoom, backgrounds, comparison overlays, and alignment marks stay separate from exported pixels.
- AI actions use the existing provider selector, before-and-after review, placement, isolation, and approval flow. A generated result can be kept in an individual animation frame. A stale result can be opened separately. A new directional pose still needs artistic review and manual corrections for proportions, lighting, and perspective.

## Formats and portability

Editable `.pixelmotion` version 1 files begin with `PIXMOT1\n` followed by a little-endian 32-bit JSON header length, a bounded UTF-8 header, and length-prefixed PNG blobs. The header carries canvas size, movement names and descriptions, directions, frame order and timing, layer offsets, artwork-piece IDs and source revisions, connections, poses, easing, and guides. SHA-256 checksums detect damaged PNG blobs before rendering. Layers and references are embedded as editable artwork records. Saved animations reopen without looking up earlier library or drawing files. Existing drawing and component formats remain available.

Sprite sheets use PNG and a companion file named `<base>.frames.json` with format `pixel-art-studio-sprite-sheet` version 1. The `sheets` array contains sibling PNG file names and dimensions. Each `frames` record gives its zero-based sheet number, `x` and `y` pixel coordinates measured from the upper left, `width` and `height`, `duration_ms`, movement name and identity, direction, and the one-based source `frame` number. `origin` and `ground` refer to coordinates within an exported frame. The order of records is the export order. A sheet can use rows, columns, spacing, padding, transparent or white backgrounds, and optional explicit output dimensions. Sheets exceeding the maximum page size are split. The companion import restores dimensions, frame order and timing. Grid or manual-rectangle imports use the default frame duration if there is no companion.

Individual frames export as transparent PNG. Animated PNG exports use RGBA8, full-frame source replacement, millisecond durations, and either one play or looping. This maintains gradual transparency and full color in APNG-compatible viewers. Verification also decodes the animation and compares its pixels to individual PNG exports. [W3C PNG specification](https://www.w3.org/TR/2025/REC-png-3-20250624/)

## Windows developer walkthroughs

| Walkthrough | Observed workflow |
| --- | --- |
| **A. Tern Keeper** | Drew an original assembled character, set leg and body poses, linked a hand-held beacon to its sleeve, previewed the walk, converted poses to editable pictures, and corrected one picture manually. Saved, reopened, and exported the animation. |
| **B. Tern Keeper directions** | Named three directions, made a mirrored movement and a separately corrected view, and exported the selected direction independently. |
| **C. Reedwater Windmill** | Created a tower, turning sails and connected hub, checked the marked rotation point and changing picture durations, previewed looping motion, and exported the animation. |
| **D. Amber Lantern Bloom** | Started with a blank project, created an effect with ellipse and freeform shapes, duplicated and refined frames, compared previous and following pictures, recolored selected frames, and exported a sheet and separate transparent frames. |
| **E. Mothlight Study** | Generated a moth through the installed offline provider, isolated and placed it on its own layer, and added a manual correction. The frames on either side remained byte-identical. Reopened the editable animation and exported its movement. |
| **F. Amber sheet roundtrip** | Exported a spaced and padded sheet, selected only the intended grid frames for import, and used the companion file in an independent animation to recover the same dimensions, frame order, pixels, transparency, and timing. Separately tested hand-selected rectangles. |

Test code drove the actual Windows desktop app, including its drawing controls, playback, review dialogs, and file actions. These are developer walkthroughs. Independent human usability testing remains open.

- [Welcome entry](screenshots/pass-7/00-welcome-animation-entry.jpg) and [a saved character animation](screenshots/pass-7/03-saved-character-walk.jpg)
- [Character important poses](screenshots/pass-7/01-character-important-poses.jpg) and [direction-specific artwork](screenshots/pass-7/02-independent-viewing-directions.jpg)
- [Linked windmill rotation](screenshots/pass-7/04-windmill-linked-rotation.jpg) and [windmill playback](screenshots/pass-7/05-windmill-playback.jpg)
- [Nearby picture comparison](screenshots/pass-7/06-hand-drawn-effect-comparison.jpg), [the 980 × 685 layout](screenshots/pass-7/06-comparison-compact.jpg), [sprite sheet preview](screenshots/pass-7/07-export-transparent-sprite-sheet.jpg), [grid import](screenshots/pass-7/08-import-sprite-sheet-grid.jpg), and [reopened animation](screenshots/pass-7/09-reopened-sprite-sheet-animation.jpg)
- [Real offline generation](screenshots/pass-7/10-offline-generated-moth.jpg), [isolation and placement](screenshots/pass-7/11-isolate-and-place-moth.jpg), and [the edited frame](screenshots/pass-7/12-edited-offline-animation-frame.jpg)

## Real offline generation

The development PC has an AMD Ryzen 5 5600G, 31.4 GiB RAM, and an AMD Radeon RX 6600 with 8 GiB of dedicated graphics memory. The approved stable-diffusion.cpp Vulkan runtime `master-1203-da1c031` and existing Stable Diffusion 1.5 weights generated a 512 × 512 cyan moth using seed 70717. Package sizes, sources, and licensing are documented in the [Pass 4B report](pass-4b-completion.md).

The external connection control succeeded on the host. The Windows AppContainer token had zero capabilities and the matching public-IP HTTPS probe failed to connect. In the AppContainer, the inference executable generated the moth in **31.58 seconds** with **1,126.7 MiB peak working set**. The isolated image SHA-256 begins `1714bf9a9ff18c4d`. This verifies network-isolated inference. The Windows desktop walkthrough separately verifies the existing Godot provider and the edited animation.

Desktop generation on Vulkan0 took **17.19 seconds** at 1,440 × 900 and **16.89 seconds** at 980 × 685. Godot's peak tracked allocations for the complete respective walkthroughs were **88.5 MiB** and **82.8 MiB**. These allocations cover the studio, while the isolated working set measures the inference executable.

Simulated responses verified online approval, shared result handling, and stale protection. Live OpenAI verification remains open. The tests used zero API credits.

## Verification commands

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b','5','6','7') {
    & $godot --headless --path . --script "res://tests/pass_${suite}.gd"
}
$modelFolder = (Resolve-Path 'build\offline-ai-validation\store').Path
foreach ($screen in '1440x900','980x685') {
    & $godot --path . --resolution $screen --script res://tests/pass_7.gd --quit-after 15000 -- --desktop --real --model-dir $modelFolder
}
& $godot --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& $godot --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
& $godot --headless --path . --script res://tests/pass_7.gd -- --benchmark
git diff --check
```

```powershell
$offline = (Resolve-Path 'build\offline-ai-validation').Path
$engine = Join-Path $offline 'vulkan\sd-cli.exe'
$model = Join-Path $offline 'packages\v1-5-pruned-emaonly.safetensors'
curl.exe --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass7-network (Get-Command curl.exe).Source --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass7-blue-moth $engine --mode img_gen --model $model --prompt 'One small cyan and cream moth in flight, spread wings with bold readable outlines, centered sprite, clearly separated from a completely flat rust orange background, clean chunky hand-pixelled game art, no words' --negative-prompt 'watermark, signature, text, extra insects' --output '@OUTPUT@\pass7-isolated-blue-moth.png' --width 512 --height 512 --steps 20 --seed 70717 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

The independent Python decoder checked APNG checksums, chunk order, frame count and timing, and decoded RGBA pixels. The effect's 80, 150, and 230 ms frames matched its three transparent still PNGs byte-for-byte. The character contained seven distinct images over nine frames, and the windmill contained twelve distinct images with its authored 65 and 90 ms timings.

```powershell
$run = 'build/pass-7-95837819ae'
python tests/verify_animated_png.py "$run/amber-effect-animated.png" --plays 1 --durations 80 150 230 --stills "$run/amber-effect-001.png" "$run/amber-effect-002.png" "$run/amber-effect-003.png"
python tests/verify_animated_png.py "$run/tern-keeper-animated.png" --plays 0
python tests/verify_animated_png.py "$run/windmill-animated.png" --plays 0 --durations 65 90 65 65 65 90 65 65 65 90 65 65
python tests/verify_animated_png.py "$run/mothlight-animated.png" --plays 0 --durations 80 150 230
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
| Pass 7 headless | 87 | 0 |
| Pass 3 Windows desktop | 74 | 0 |
| Pass 4 Windows desktop with simulated provider | 98 | 0 |
| Pass 7 desktop at 1,440 × 900 with real offline generation | 112 | 0 |
| Pass 7 desktop at 980 × 685 with real offline generation | 112 | 0 |

The compact 4,096 × 4,096 animation with 32 pictures shared 101 compressed pixel bytes and saved to a 3,115-byte file. Eight previews, save, and reopen took 15–24 ms. A separate 960 × 640 run with four painted layers and moving pieces averaged 96.1 ms for each uncached Fit-view preview and 283.2 ms per full-size frame. It shared 29,693 compressed pixel bytes and peaked at 75.4 MiB of tracked Godot allocations. The denser workload can miss previews at fast playback settings. Cached previews and exported frame timing are independent from this uncached render time.

Verification reran after fixing intermediate issues in the desktop harness and interface. An earlier harness run stopped after inference while waiting for a renderer signal. The final walkthrough explicitly rendered its screenshots and completed with the counts above.

## Resource limits and decisions

- Animation keeps the 4,096-pixel drawing limit and the existing painted layer safeguards. At most 24 movements, 120 frames per movement, 720 frames per project, 128 MiB of compressed artwork, and 96 MiB or 30 retained animation undo actions are allowed. Individual duration ranges from 20 to 10,000 milliseconds. Repeated unchanged pictures can share compressed frame data. Only editing and rendering decode the local regions that hold artwork.
- The same piece can follow multiple levels of parent movement through explicitly linked components. Geometry uses nearest-neighbor pixel sampling. Each picture has one shared canvas size. Transforming a piece or applying a batch move can trim pixels outside that canvas. Complex movement or changing silhouettes can require drawing new frames.
- Playback schedules previews asynchronously and retains a bounded cache. Dense large artwork can miss previews at high playback speeds, especially in Actual pixels view. A timing-accurate finished export uses the full frame data. The 4,096-pixel measurement used compact visible artwork.
- Split sheets, stills, and animated PNG preserve the original export resolution unless the user explicitly chooses a different picture size. Animated PNG is capped at 192 MiB per file. Users can use sheets or individual PNGs for destinations that require other animated formats. The studio exports each file atomically. A failure partway through a multi-file export can leave completed files on disk.
- Multi-machine transfer was verified with self-contained files on the development PC. Inference on a second physical computer or another GPU, independent usability acceptance, and live OpenAI use remain unverified for this pass.

## Publication and open verification

Pass 7 chose animated PNG for its full color, transparency, and frame timing. It also introduced a separate editable animation file so the existing drawing, character, component, and assembly formats remain compatible. The published changes to this report are recorded in the [GitHub commit history for Pass 7](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/docs/pass-7-completion.md).

The desktop and regression runs finished with zero failures. The dense-preview timing and multi-file export behavior above are known limitations. Independent usability review and a second physical computer remain open verification items for the owner’s broader prototype review.
