# Pixel Art Studio 1.5.0 verification and delivery

Verified December 8, 2026. The Windows build uses implementation commit [`868461f9bbd68adc97ff4c36dbb7c35535ee2294`](https://github.com/Revty79/serrian-tide-pixel-art-studio/commit/868461f9bbd68adc97ff4c36dbb7c35535ee2294). The completion receipt, captures, and example project are on [`main`](https://github.com/Revty79/serrian-tide-pixel-art-studio/tree/main).

## Workflows and findings

- **Character Production** links the current editable animation, approved character artwork, directional references, and movements. It supports independent variations, project checklists, component browsing, a movement-and-direction overview, repair, and export. An approved drawing opened from the original local file keeps its layers. A portable project can show the embedded PNG reference when the independent source drawing is elsewhere. [Character workspace capture](screenshots/v2-character-production/01-character.jpg)
- **Timeline** group drag-and-drop changes the saved order, playback, and export. Frame IDs, timing and important poses travel with the frame. The controls can edit, repair, duplicate, disable, enable, or remove selected pictures. Undo and Redo restore ordering and enabled states. Inspect Complete Sequence to see disabled pictures again without changing whether they export. [Compact timeline capture](screenshots/v2-character-production/02-timeline.jpg)
- **Scale and framing** share one set of canvas dimensions and guides across related movements. A wide pose shows the space required before accepting a smaller visible size. Adding space keeps the previous artwork and origins fixed. A common scale change previews and applies one proportionally scaled result to the project; Undo restores the previous copies. [Finished preview capture](screenshots/v2-character-production/03-game-preview.jpg)
- **New movement** clears unrelated result presentation, text and stages. It starts from the matching approved reference where one exists and retains applicable dimensions and preferences. An earlier returned picture remains recoverable in History. The supplied versioned prompts now distinguish front, side, back and turning, in-place versus traveling, loop versus play-once, and pixel versus painted art. [Movement prompt library](movement-templates.md)
- **Provider management** exposes independent credentials, model choices, capabilities, and spending controls. Gemini, Stability AI, and FLUX use documented APIs. ComfyUI supports a configured local or HTTPS server and reviewed standard-node workflow. Existing OpenAI and installed Stable Diffusion paths stay available. [Capability and verification matrix](ai-providers.md) · [Compact provider manager](screenshots/v2-character-production/04-provider-manager.jpg)
- **Discovery and export** reopen saved animations from Welcome or Artwork Library and provide a finished preview with backgrounds and crisp pixel sizes. Selected movements can be exported together. Individual pictures, APNG, sprite sheets, and existing engine profiles remain available. [Editable example, APNG, and sprite-sheet companions](../examples/v1.5-character/)

## Owner results and current verification

The owner tested real OpenAI generation in 1.4.0, including JPEG orientation, reference-based still creation, 64 × 128 finishing, direct GIF playback, character height and ground alignment, editing, reopening, and finished export. Their project contained seven front walk pictures after removing one, six front idle pictures, and an eight-picture right-facing walk. They particularly liked the side walk. These are prior owner results. The current automated examples use synthetic artwork and do not make claims about revised live motion quality.

| Verification | Result |
| --- | --- |
| Existing headless regressions across 15 suites | 1,412 checks, zero failures after the compact navigation test was updated to check every existing studio plus Character Production |
| V1.5 headless source tests | 78 checks, zero failures on the latest implementation |
| Rendered source walkthroughs at 1440 × 900 and 980 × 685 | 78 checks at each size, zero failures |
| Exact Desktop ZIP extracted and launched on Windows | EXE product and file version 1.5.0.0. Normal startup opened a new isolated workspace. |
| Extracted package at 1440 × 900 and 980 × 685 | 85 checks at each size, zero failures, including actual localhost HTTP requests to the ComfyUI contract server |
| Existing V1.4 cleanup and repair coverage | Near-white bands, enclosed white details, single-picture repair, independently saved master, and multi-movement reopening all carried forward in the V1.4 suite |
| Independent picture consumer | Pillow read the 80 × 128 APNG as seven RGBA pictures, each with clear and solid pixels. It reported looping and delays of 130, 110, 120, 120, 130, 140 and 160 ms. The 21-frame sheet companion matched the side-view order and timings and recorded origin (32, 114) and ground row 114. |
| Spending | No credits spent in developer tests. Online response handling used synthetic credentials and simulated transport. The ComfyUI contract server returned fixture artwork over loopback instead of running an AI model. |

On Windows 11 Home with the Ryzen 5 5600G, Radeon RX 6600 and 31.4 GiB of memory, the extracted app finished eight 512 × 512 pictures in 2.67–2.92 seconds across the two windows. The source desktop suite peaked at 122.5 MiB of Godot tracked allocations including startup, artwork, and verification. Windows reported a 213.7 MiB peak working set during a separate native startup and close. The extracted EXE returned exit code zero when closed through its window. The native shutdown and some legacy tests logged Godot resource warnings. The scripted extracted walkthroughs finished without script errors.

## Index cleanup and recovery

The normal Windows profile had 700 indexed entries. The inventory matched 33 links to the Pass 2 Fashion fixtures and 650 links to the Pass 10 index benchmark, using both repository fixture paths and exact expected names. After creating and verifying a backup, the cleanup removed those 683 links. The remaining 17 entries were retained. It did not remove the underlying files. No project, collection, or recovery record was positively identified for removal. All 24 Creation History results were retained. The history, usage, workspace preferences, and Windows credential vault matched their pre-cleanup hashes. Academy records and model folders were outside the change.

The verified backup and its separate inventory are in `C:\Users\birev\AppData\Roaming\Godot\app_userdata\Pixel Art Studio\index-backup-v15-20261209T000808Z`. The backup file is `artwork.json`. For full reversal of this specific cleanup, close the studio and restore that backup to `artwork-index\artwork.json` after backing up any newer index. The tool and its mixed-index test are [in the repository](../tools/sanitize_verification_index.py).

**Artwork Library → storage → Start with a clean artwork index** is an independent, confirmed operation for future use. It creates a backup before clearing the library's links, projects, and collections. The test verified recovery material and that the underlying editable project remained on disk. Developer and automated checks now use explicit, isolated homes.

## Limits and implementation decisions

- OpenAI still and GIF compatibility remains based on prior owner live verification and current simulated regressions. Actual new-provider authentication, visual output quality, and account-dependent capabilities remain open. Current offline inference evidence is carried forward from earlier releases. The localhost ComfyUI result verifies transport and cancellation hooks, not actual third-party model inference.
- The supported ComfyUI scope is a single standard PNG result. Queued deletion is specific to the studio's job. A running workflow can continue when the studio stops waiting. Custom-node graphs and remote services with special authentication schemes were left outside the implementation. The connector and provider links are documented in [AI providers](ai-providers.md).
- The developer chose a default local reserve of US$0.25 when a connector cannot determine its exact charge. This is a planning amount. The services determine billed amounts. The manual prompt editor currently keeps one reusable custom template slot, plus the submitted instructions preserved per result in History.
- The character project uses the existing `.pixelmotion` format. Enabled-state and directional-reference fields are optional. A reference copy embedded in the project is rendered artwork; its independent local `.pixelstudio` source is the layer-bearing master. The sample project uses synthetic courier poses to exercise direction labels and ordering. No permanent game metadata or artwork style standard was imposed.
- Frame comparisons measure visible pixels, bounds, edges and timing. They cannot decide whether steps are anatomically correct or whether a reconstructed direction looks consistent. Some listed workflows are automated or developer-led. Independent beginner, accessibility, and additional owner testing remain open.

## Reproduce verification

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
$suites = @('pass_1','pass_2','pass_3','pass_4','pass_4b','pass_5','pass_6','pass_7','pass_8','pass_9','pass_10','v2_picture_conversion','v2_learning_and_sprites','v2_animation_workflows','v2_game_sprites')
foreach ($suite in $suites) {
    & $godot --headless --path . --script "res://tests/$suite.gd" --quit-after 6000
}
& $godot --headless --path . --script res://tests/v2_character_production.gd --quit-after 6200
& $godot --path . --resolution 1440x900 --script res://tests/v2_character_production.gd --quit-after 6200
& $godot --path . --resolution 980x685 --script res://tests/v2_character_production.gd --quit-after 6200
python -B tests/v15_index_cleanup.py
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1
```

To repeat the localhost workflow, run `python tests/comfy_contract_server.py --fixture tests/fixtures/v14/approved-courier.png --ready <temporary URL file>` in a separate window. Use a fresh server for each walkthrough. Run the extracted EXE with `--resolution 1440x900` or `--resolution 980x685` and `--script <absolute path to tests/v2_character_production.gd> -- --fixtures <absolute path to tests/fixtures/v14> --receipt <absolute isolated output folder> --comfy <URL in the temporary file>`.

## Portable package receipt

| Field | Verified value |
| --- | --- |
| Desktop ZIP | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.5.0 - Portable.zip` |
| File size | 35,927,955 bytes |
| SHA-256 | `86F849C698792833BD6C9CD99F72F847EF43282B6847288811DA715674750121` |
| Entries | `Pixel Art Studio.exe`, `Pixel Art Studio.pck`, `Start here.md`, `Godot-LICENSE.txt`, `Godot-NOTICES.txt` |

The desktop copy matched the build checksum and was the file used for extraction. The package includes no private artwork, application profiles, credentials, or model weights. The source staged for export was compared with the published implementation.
