# Pass 8 completion report

Verified on Windows on December 7, 2026. Pass 8 started from published Pass 7 commit `a9ad2c6a4de861c8cac15b66c750b4a20e6a5894`. The published revision of this report identifies the Pass 8 implementation in GitHub history. [Pass 8 commit history](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/docs/pass-8-completion.md)

## Specialized artwork workflows

**Welcome** and **More studios** open ten working studios. Each has optional guidance with actions for the current step. Users can start from a blank drawing, import a picture, use a sketch as a reference, describe a subject, or work with saved pieces. The specialized studios use the existing pixel editor, reusable artwork library, component placement, AI provider selector, and Animation Studio.

- **Terrain Studio** shows 2 to 6 repeats across, down, or both. It marks differences along opposing edges, wraps pencil and eraser strokes, copies border strokes to the opposite side, and shifts the old boundaries into the middle of an editable layered copy. The edge marks compare premultiplied color plus alpha, with a fixed visual threshold. Inspect the actual repeat to judge continuity.
- **Tileset Studio** stores rectangular or square layered tiles with names, tags, descriptions, and user-defined labels for all four edges. It reuses the sheet picker for grid or hand-marked rectangles. Automatic placement checks all occupied neighbors and uses the same tag when choosing an alternative to the selected tile. Unmatched transitions leave the board unchanged. The temporary board supports paint, fill, erase, replace, grid visibility, zoom, a reusable-object layer, and embedded timed movements on tiles.
- **Connected Sections** divides an overview into exact rectangles, including uneven grid divisions. Each section carries its own layers, drawing dimensions, position, and footprint. A more detailed replacement can retain the same footprint. The preview identifies touching pairs, uncovered positions, and overlaps. Users can inspect shared edges, open a neighbor as a guide, and export selected editable drawings, PNGs, and positions.
- **Building, Character, Creature, Equipment, and Object Studios** share artwork notes, comparisons, editable layer plans, named attachment points, and manual placement. Character Studio can send artwork directly to Fashion or Animation Studio and offers the body-shape tool as an optional entry point. Equipment placement adapts a stored copy using the artist's connection points and manual changes.
- **Effects Studio** adds a local glow with independently adjustable size, strength, placement, and two colors. The glow is a compact editable layer. Frames, position, size, opacity, timing, and looping use Animation Studio and its established sheet and animated PNG exports.
- **Icon & Interface Studio** previews independent icons at 16 to 128 display pixels or Fit. It can show a light, dark, or transparency background and compares related pictures. A resizable frame stores four border thicknesses and repeat or stretch choices. Preview uses a shared display scale for the original and the resized copy. Export writes transparent PNGs and optional region metadata.

Collection notes support optional shared color swatches, viewing angle, light direction, intended dimensions, and a style description. Artwork references travel with the collection. The studio continues to ask approval for online uploads and charges. Offline processing uses the installed local model and shares the normal result review, editing, save, and export flow.

## Editable and export formats

- **Editable collection**. `.pixelcollection` version 1 starts with ASCII `PIXCOL1\n`, a little-endian 32-bit UTF-8 JSON header length, and a bounded JSON header. The header stores the collection name, shared notes, tile and test board dimensions, ground and object placements, and artwork records. Records include a stable ID, kind, name, editable drawing size, overview rectangle, tile edges, tags, description, optional panel settings, and optional animation frames with milliseconds. Cell coordinates start at the top left and use zero-based `[x, y, id]` entries. Each compressed artwork record uses the same compact editable layer and reference representation as animation frames. Immutable artwork records can be shared between copies. PNG buffers are length-prefixed with SHA-256 checksums in the header. The collection contains the pixels it needs and works independently of library paths and original animation files.
- **Tile sheets**. The transparent PNGs stay at the tile's original resolution. Page size is limited to 4,096 pixels per side and overflow creates numbered pages. The version 1 `.tiles.json` companion uses format `pixel-art-studio-tiles`. Its `sheets` array lists sibling file names and pixel dimensions. Its ordered `tiles` entries include the zero-based sheet index, `[x, y, width, height]` in top-left coordinates, name, tag, description, and edge labels in top, right, bottom, left order. Sheets export the base artwork and the collection holds the test tile's optional movement.
- **Sections**. Version 1 `.sections.json` uses format `pixel-art-studio-sections` and records each section's ID, name, drawing size, overview `[x, y, width, height]`, and description. A grouped export adds the relative sibling names of the editable `.pixelstudio` copy and its flattened PNG. Overview units are chosen by the artist. The file includes touching pairs, uncovered positions in the enclosing rectangle, and the number of overlapping pairs.
- **Interface regions**. Version 1 `.regions.json` uses format `pixel-art-studio-interface-regions` and records the original PNG's sibling file name, pixel dimensions, and the four border thicknesses measured inward from the source edges. Corner rectangles keep their size. Horizontal and vertical edges either repeat or stretch along their long axis, and the center repeats or stretches on both axes. Repeats clip at the end of the available space, and stretches use nearest-neighbor sampling. **Export at panel size** writes the resized pixels as a separate image.

## Windows developer walkthroughs

The test suite drove the standalone Godot application with Windows desktop controls, drawing input, placement dialogs, and file actions. It used newly drawn or generated samples made for this pass. Independent human usability testing remains open.

| Walkthrough | Observed workflow |
| --- | --- |
| A. Lakeside terrain | Created grass, soil, water, and two boundaries. Checked repeats, shifted a deliberately mismatched edge, corrected it through the shared canvas, and used edge labels to resolve a missing transition in the 10 × 7 tile test. Animated the water. Saved the editable tileset and exported a transparent sheet and descriptions. [Visible join](screenshots/pass-8/01-terrain-visible-join.jpg) · [Corrected repeat](screenshots/pass-8/02-terrain-corrected-repeat.jpg) · [Test board with a warning](screenshots/pass-8/03-painted-tileset-and-water.jpg) · [Connected transitions](screenshots/pass-8/03b-connected-terrain-transitions.jpg) |
| B. Bracken Reach | Split a 116 × 72 overview into two editable sections, replaced one with a 116 × 144 detailed drawing, compared and manually corrected the shared edge with the other section beside it, and reopened the saved arrangement. Exported a selected editable section, PNG, and positions. [Overview](screenshots/pass-8/04-connected-sections-overview.jpg) · [Edge comparison](screenshots/pass-8/05-section-edge-comparison.jpg) · [Corrected edge](screenshots/pass-8/05b-section-after-edge-correction.jpg) |
| C. Copperglass Observatory | Made original walls, roof, window, door, and decorative flag. Matched connection points in the placement preview and checked independent layers in the portable assembly. Exported the finished artwork. [Walls](screenshots/pass-8/06-building-start-and-placement-guides.jpg) · [Attaching the roof](screenshots/pass-8/07-building-attaching-roof.jpg) · [Finished structure](screenshots/pass-8/08-finished-building.jpg) |
| D. Character and creature | Created Mira from original layers and added a reusable scarf. Edited a separate character variation. Built a Saffron Glider with a custom fin connection, then opened it in Animation Studio and saved custom directions and separate movements. [Original character](screenshots/pass-8/09-original-character-study.jpg) · [Original creature](screenshots/pass-8/10-original-creature-study.jpg) · [Animation handoff](screenshots/pass-8/11-creature-animation-handoff.jpg) |
| E. Equipment and props | Saved a ferry lantern as reusable equipment and attached a copy to the compatible character. Created an unrelated tide gauge, saved it for reuse, and placed it on the test area. [Equipment placement](screenshots/pass-8/12-equipment-placement-on-character.jpg) · [Original prop](screenshots/pass-8/13-original-environmental-object.jpg) · [Prop in a tile test](screenshots/pass-8/14-reusable-object-on-test-area.jpg) |
| F. Ripple Seed | Created a hand-painted light effect, added a compact adjustable glow, and animated its size and transparency. Exported an animated PNG and sprite sheet. A separate decoder confirmed three distinct transparent pictures at 72, 115, and 210 ms. [Glow preview](screenshots/pass-8/15-effects-custom-glow.jpg) · [Animation timing and fade](screenshots/pass-8/16-effects-fade-and-timing.jpg) |
| G. Bracken interface artwork | Compared original related icons and their display sizes, shared a palette, marked a frame's fixed corners, previewed 137 × 53 and 87 × 95 targets, and exported original PNG artwork with region data. [Icon collection](screenshots/pass-8/17-interface-icon-collection.jpg) · [Wide frame](screenshots/pass-8/18-interface-resizable-wide.jpg) · [Tall frame](screenshots/pass-8/19-interface-resizable-tall.jpg) |
| H. Offline lantern | Made a new lantern with the installed local Stable Diffusion 1.5 provider. Added hand-painted light details on a new layer, saved and reopened the result, and used it as an independent object in Tileset Studio. [Actual offline result](screenshots/pass-8/20-real-offline-object-creation.jpg) · [Editable local correction](screenshots/pass-8/21-offline-artwork-edited-in-layers.jpg) · [Reused in the tile test](screenshots/pass-8/22-offline-artwork-reused-in-tiles.jpg) |

[Terrain board at 980 × 685](screenshots/pass-8/compact-terrain-test.jpg) · [Interface preview at 980 × 685](screenshots/pass-8/compact-interface-preview.jpg)

## Offline verification

The development PC uses an AMD Ryzen 5 5600G, 31.4 GiB RAM, and an AMD Radeon RX 6600 with 8 GiB of dedicated memory. The installed approved stable-diffusion.cpp Vulkan runtime and SD 1.5 package came from Pass 4B. The local setup, license, model sizes, and device-specific support are documented there. [Pass 4B hardware, packages, and licensing](pass-4b-completion.md)

The host HTTPS request to the control address returned HTTP 200. The matching request in Windows AppContainer failed to connect with exit code 7. The same AppContainer setup reported zero capabilities and generated a new 512 × 512 lantern with seed 80817 in **28.55 seconds**, with **1,214.1 MiB** peak sampled Windows process working set. The isolated output's SHA-256 was `02945a910246e870a004a94665ff758b5df1236ee7c76a1bafac30e7a4ef989f`. This measures the isolated inference executable. The desktop runs separately exercised the studio's real provider and edit-and-reuse workflow. The application tests verified approval through the simulated online transport and used **zero API credits**. Live OpenAI use and inference on another physical computer remain open verification items.

## Commands

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b','5','6','7','8') {
    & $godot --headless --path . --script "res://tests/pass_${suite}.gd"
}
& $godot --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& $godot --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
foreach ($suite in '5','6','7') {
    foreach ($screen in '1440x900','980x685') {
        & $godot --path . --resolution $screen --script "res://tests/pass_${suite}.gd" --quit-after 12000 -- --desktop
    }
}
$models = (Resolve-Path 'build/offline-ai-validation/store').Path
foreach ($screen in '1440x900','980x685') {
    & $godot --path . --resolution $screen --script res://tests/pass_8.gd --quit-after 14000 -- --desktop --real --model-dir $models
}
```

```powershell
$offline = (Resolve-Path 'build/offline-ai-validation').Path
$engine = Join-Path $offline 'vulkan/sd-cli.exe'
$weights = Join-Path $offline 'packages/v1-5-pruned-emaonly.safetensors'
curl.exe --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass8-network (Get-Command curl.exe).Source --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass8-lantern $engine --mode img_gen --model $weights --prompt 'One small fantasy copper lantern with a teal glass flame, three-quarter view, bold readable outline, hand-pixelled game prop, centered and separated from a perfectly flat dark purple background, no letters' --negative-prompt 'text, watermark, signature, extra lanterns' --output '@OUTPUT@\pass8-lantern.png' --width 512 --height 512 --steps 20 --seed 80817 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

Independent APNG validation on the two final Windows outputs returned the same 88 × 72 dimensions, three distinct transparent pictures, 72, 115, and 210 ms durations, and looping.

```powershell
foreach ($run in 'pass-8-103a461de6','pass-8-1c945fdee0') {
    python tests/verify_animated_png.py "build/$run/ripple-animated.png" --plays 0 --durations 72 115 210
}
```

## Test results

| Run | Checks passed | Failures |
| --- | ---: | ---: |
| Pass 1 headless, including all current studio navigation entries | 101 | 0 |
| Pass 2 headless | 114 | 0 |
| Pass 3 headless | 65 | 0 |
| Pass 4 headless | 92 | 0 |
| Pass 4B headless | 13 | 0 |
| Pass 5 headless | 101 | 0 |
| Pass 6 headless | 216 | 0 |
| Pass 7 headless | 87 | 0 |
| Pass 8 headless | 193 | 0 |
| Pass 3 Windows at 1,440 × 900 | 74 | 0 |
| Pass 4 Windows at 1,440 × 900 with simulated online generation | 98 | 0 |
| Pass 5 Windows at 1,440 × 900 and 980 × 685 | 119 per run | 0 |
| Pass 6 Windows at 1,440 × 900 and 980 × 685 | 251 per run | 0 |
| Pass 7 Windows at 1,440 × 900 and 980 × 685 | 98 per run | 0 |
| Pass 8 Windows at 1,440 × 900 with real offline generation | 228 | 0 |
| Pass 8 Windows at 980 × 685 with real offline generation | 228 | 0 |

The studio's offline Vulkan0 request took **14.91 seconds** at 1,440 × 900 and **14.92 seconds** at 980 × 685. Both final desktop runs reached **94.6 MiB** of Godot tracked allocations. The final headless Pass 8 suite reached **87.5 MiB**. These figures measure Godot separately from the inference executable.

## Measurements, decisions, and open verification

- Collections support a 4,096 × 4,096 drawing, up to 128 artwork records, 80 MiB of compressed artwork, up to 24 undo actions or 40 MiB of retained history, and a 24 × 24 test area. A movement on a tile has at most 24 pictures, with 96 retained animated tile pictures per collection. An overview splits into up to 64 independently editable sections. Sheet and image operations check memory before allocating the output.
- The 4,096 × 4,096 workload stored 64 records sharing a compact 8 × 13 painted area. The shared compressed payload used 93 bytes in a 14,269-byte collection. Capture, save, and reopen took 15–35 ms in the final runs. The 960 × 640 overview test divided four painted layers into six sections and reopened them in 168–208 ms. It used 18,640 compressed pixel bytes in a 29,750-byte collection.
- Native previews use bounded thumbnails and retain editable source pixels. Dense images can take longer to open or sample. A large resized frame can use a reduced display preview while export evaluates the regions at the requested resolution. Multi-file exports can leave finished files in place if a later file fails.
- Pass 8 uses user-named edge labels, axis-aligned section footprints, and nine rectangular panel regions. The test area uses one object per cell. Art direction, shared palettes, attachment fitting, and checking seamless transitions stay in the artist's control.
- Portability was exercised by reopening self-contained files and verifying references, layers, positions, and timings on this Windows PC. Independent usability testing and live OpenAI verification remain open. A second computer uses its own model installation and needs its own hardware verification.
- During development, an earlier run exposed a focus conflict when opening the next export dialog and a missing optional placement field when resizing a restored layer. Both were corrected before the final runs. The remaining design and resource limits are documented above.
