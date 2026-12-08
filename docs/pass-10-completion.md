# Pass 10 completion report

December 7, 2026 · Pixel Art Studio 1.0.0 V1 prototype

The preceding nine passes and the offline AI milestone are accounted for in the [requirements inventory](v1-requirements.md). Pass 10 delivers the integrated V1 prototype, a portable Windows x64 build, bounded automatic recovery, direct placement from the indexed library, direct JPEG import, and revised help. Development stops at the V1 review boundary. See [release notes and current limits](v1-release-notes.md) and the [future refinement backlog](v2-refinement-backlog.md).

## Windows build and launch

- Local distributable at `D:\serrian-tide-pixel-art-studio\build\release\Pixel Art Studio V1 Windows x64 ae797fb406.zip`.
- SHA-256 `b9ef0fcc72fd16ba5e789334b9ff931986b176d3f3b5a072655caee8b4a86e20`. ZIP size 35,609,988 bytes.
- Contains `Pixel Art Studio.exe`, `Pixel Art Studio.pck`, `Start here.md`, and Godot MIT and third-party notices. The EXE reports product **Pixel Art Studio** and version **1.0.0.0**. Engine and exported project data are paired in one folder.
- In File Explorer, choose **Extract All** and double-click **Pixel Art Studio.exe** inside the extracted folder. The unsigned release may show a Windows publisher warning. The standard package includes no model weights, separate model runtime, credentials, or personal artwork. [Install and update instructions](windows-install-and-update.md)
- The tested Godot 4.5.2 export template matches the executable entry in the official archive. The archive SHA-256 matched the publisher digest `ea50e5183f057d42b22120d0d0340205b98f51f8ff13c33c70fd4ac9077d2019`. [Godot 4.5.2 release](https://github.com/godotengine/godot-builds/releases/tag/4.5.2-stable) · [Windows export guide](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_windows.html)

The actual standalone application launched from an isolated Windows install directory. The desktop walkthrough made a 32 × 32 drawing on the blank canvas, saved editable artwork, and exported PNG. An independent pixel check found both alpha 0 and alpha 255 in the 32-bit PNG. The final ZIP was extracted independently and reopened the drawing. The saved drawing and app preferences retained their SHA-256 hashes. Opening work refreshed the index and the drawing remained listed. The model, history, recovery, and artwork folders use the personal-data location rather than the installation folder. No second physical computer was available. [Packaged Quick start](screenshots/pass-10/01-packaged-quick-start.png) · [Reopened in the final build](screenshots/pass-10/02-packaged-reopened.png)

## Desktop integration walkthroughs

| Walkthrough | Observed result |
|---|---|
| A. Original character to game animation | Drew an original character and separate carried equipment, retained grouped layers and points, saved and reopened the assembly, timed named movements and directions, and opened the exported result in a separate Godot project and Phaser page. Passes 6, 7, and 9 covered setup, independent parts, frame edits, and playback. [Character and animation walkthrough](pass-7-completion.md) |
| B. World artwork to Atlas-ready package | Created the overview and regions, inspected edges, retained separate footprints and pixel resolutions, and included a labeled tileset, terrain, and environmental artwork. An independent parser validated 10 PNGs, four artwork items, two regions, three tiles, one animated tile, and two different region footprints. [World artwork walkthrough](pass-8-completion.md) |
| C. Photograph to reusable artwork | Imported a local JPEG backed by the Clementine lunar images, previewed fewer pixels and colors, traced an area, painted a highlight on a separate layer, and saved and reopened a transparent editable piece. The original JPEG hash matched after the workflow. Credit NASA/JPL/USGS. [NASA photo source](https://science.nasa.gov/photojournal/nearside-of-earths-moon-as-seen-by-the-clementine-spacecraft/) · [Reusable study in the editor](screenshots/pass-10/05-photo-to-piece.jpg) |
| D. Offline AI creative session | Repeated real local generation in the normal and compact desktop studio. Refined a subject on independent layers, saved and reopened the editable result, exported it, and added it to the project. CPU-only and SDXL were exercised through the app provider, separately from independently network-isolated runs. [Offline artwork in the drawing workspace](screenshots/pass-10/06-offline-artwork.jpg) |
| E. Manual creative session | Created empty artwork, painted pixels with no AI request, put components on editable layers, and verified Undo, source preservation, saving, reopening and PNG export. The packaged drawing walkthrough independently exercised the blank canvas and pencil. |
| F. Website artwork | Verified PNG transparency, JPEG and WebP decoding, repeating terrain, and resizable 74 × 40 interface artwork in a browser. A separate PNG decoder verified three distinct transparent animated frames with 72, 110 and 174 ms durations and continuous looping. [Website and profile evidence](pass-9-completion.md) |
| G. Artwork portability | Verified nine payloads, one project and six collections. Imported into a separate library, reopened and changed editable art, and checked that the original drawing and reusable sources retained their hashes. |
| H. Recovery and backup | Tested automatic and incomplete writes, separate recovered artwork, and preservation of the ordinary save. Forced a restart of an isolated Windows installation and opened original and recovered artwork through the actual release’s chooser. The independently validated backup contained eleven payloads, two projects and six collections, plus selected revisions. Restored editable drawings, motion, assemblies, and collections into a separate library. Rejected damaged payloads and unsafe paths. Duplicate identities imported as independent copies. [Recovery choices](screenshots/pass-10/03-recovery.jpg) · [Packaged recovery after a restart](screenshots/pass-10/07-packaged-recovery.png) · [Recovered pixels](screenshots/pass-10/08-packaged-recovered-copy.png) |
| I. Windows application | Unzipped and launched the portable EXE, created and saved artwork, exported a transparent PNG, then reopened it in a freshly extracted build. The exact final EXE also started headless in the external-network-blocked Windows AppContainer. |

All desktop walkthroughs were performed by a developer or driven through the app’s interface in a regression suite. The compact welcome navigation and dialog titles were corrected after the first package review. Keyboard shortcuts and focus styling have existing coverage. Independent assistive-technology testing and a structured first-time user study remain open.

## Recovery, scalability, and performance

Recovery writes a separate payload and publishes its index only after validating the completed length. An interrupted replacement leaves the earlier copy available. The chooser can open a separate editable copy, open the last normally saved original, or discard the automatic copy after confirmation. The source file stays protected until a new name is chosen. Recovery covers drawings and assemblies, original construction, template Fashion, animations, specialized collections, and unsaved animation frame pixels. The frame pixels open in Draw Artwork and can be added back to the timeline. Recovery is bounded at 12 copies and 768 MiB. A file is eligible after four seconds without changes and again after twenty seconds between saved snapshots of the same work.

The quick reusable shelf keeps its 512-entry guard. **Search the full Artwork Library** opens the filtered, paged catalog. From there a reusable piece uses the existing placement preview, opens as a body, or goes into the object workspace. Copies hold independent editable layers. A uniquely registered available source can be used for an explicit revision update. The 650-piece test generated actual layered files, registered them, found the final piece, and placed it. The 5,000-item catalog receipt covers its separate index guard. [Search beyond the shelf limit](screenshots/pass-10/04-indexed-components.jpg)

| Test workload | Observed result |
|---|---|
| 4,096-square reverse selection from a rectangle | 5,371 ms at baseline. 94–111 ms after the fix. Byte-level checks matched the old alpha and edge pixels. A related change preserves the final run of each row when combining irregular selections. |
| 4,096 square, two populated drawing layers | 8 ms first edit, 1,380 ms save, 269 ms reopen, 741 ms PNG export. 128 MiB painted-layer buffers and 0.031 MiB history for this fixture. Peak Godot tracked allocation 386.5 MiB. |
| Compact animation, 4,096-square canvas | 32 mostly transparent pictures, eight previews and save/reopen in 16 ms. 101 stored pixel bytes, 3,115 byte file. Limits remain at 120 frames per movement, 720 total, 24 movements and 128 MiB stored image data. |
| Collection on a compact 4,096-square canvas | 64 records in 17 ms to capture, save and reopen. One separate 960 × 640 four-layer division into six detailed sections took 180 ms. |
| 650 reusable source files | File generation, cataloging, search and placement took 1.52–1.56 s in the final desktop runs. The two Pass 10 desktop processes reached 103.4 MiB of Godot tracked allocation. |
| 5,000 catalog entries | 2,009 ms initial index, 218 ms reopen, 34.4 ms exact search, 181 ms first page, 97 ms to export 24 results. Peak engine allocation 153.9 MiB during the larger suite. |

Numbers reflect the named fixtures on the development machine. Irregular masks, effects, populated animation frames, and large transparent canvases have different memory and time costs. Broad performance acceptance on other computers remains open.

## Genuine offline inference

Loaded the approved stable-diffusion.cpp Windows runtime at commit `da1c031`. Test host had Windows x64, an AMD Ryzen 5 5600G, 31.4 GiB system RAM, an 8 GiB AMD Radeon RX 6600, and an integrated Radeon adapter with shared memory. Its Vulkan driver reported both adapters. The raw runtime work below used Windows AppContainers with zero network capabilities. A probe to the same external address that answered outside the container failed inside it.

| Model and execution | Pixels and steps | Wall time | Peak Windows process working set |
|---|---|---|---|
| SD 1.5, RX 6600, Vulkan0, lantern | 512 × 512, 12 | 25.37 s | 1,269.4 MiB |
| SD 1.5, RX 6600, Vulkan0, lighthouse | 512 × 512, 12 | 14.24 s | 1,214.1 MiB |
| SD 1.5, integrated Radeon, Vulkan1 | 384 × 384, 8 | 28.45 s | 3,031.2 MiB |
| SD 1.5, processor only, six threads | 512 × 512, 12 | 143.58 s | 2,835.9 MiB |
| SDXL, RX 6600, Vulkan0 | 1,024 × 1,024, 12 | 57.23 s | 508.5 MiB |

Working set measures Windows process memory. On the SDXL run the runtime separately reported 1,849.31 MB denoising weights, a 1,721.73 MB denoising buffer, and a 480 MB tiled decode buffer on the graphics card. SD 1.5 weights occupied 4,265,146,304 bytes, SDXL weights 2,709,379,488 bytes, and the unpacked Vulkan runtime 92,370,138 bytes. The compressed CPU and Vulkan runtime packages were 20,493,419 and 32,527,297 bytes.

The RX 6600 prompt pair used the same seed and settings and produced different decoded artwork and different SHA-256 hashes. SD 1.5 and SDXL can suggest composition and large shapes. Neither verified package promises a clean palette, precise isolated edges, or consistent characters across results. Manual cleanup and the studio’s conversion/placement tools are available. The first isolated CPU attempt with the standalone CPU package returned Windows loader status `0xc0000135`. The isolated receipt used the verified Vulkan distribution explicitly set to its CPU backend. The ordinary app installation’s CPU package separately generated a 512-square picture in 165.28 s. The ordinarily launched app generated a 1,024-square SDXL result in 107.34 s, with generation, local history and editing tested independently of the online provider.

The final packaged app started under the network block in 2.92 s with a 134.3 MiB process working set. Full installed-model inference through the interactive app was verified outside the AppContainer. In the SD 1.5 provider suite, two prompted results took 15.13 s and 15.23 s, and the starting-picture edit took 10.34 s. All 28 checks passed. No paid or external service was used for those generations. Portability beyond the tested AMD devices and Windows remains open. Model licenses, sources, verified transfer, and supported reference operations are recorded in the [offline AI documentation](pass-4b-completion.md).

## Security, data handling, and online service

The online provider uses the documented GPT Image 2.6 Sunburst image generation and edit endpoints. The review checked approved request construction, three bounded references, PNG output and transparency, selected-area work and preservation outside the editor’s exact mask, cancellation, stale-request protection, allowance and history behavior. Those integration checks used clearly labeled simulated responses. Live endpoint acceptance remains outstanding. No API credits were consumed. [Model documentation](https://developers.openai.com/api/docs/models/gpt-image-2.6-sunburst) · [Generation API](https://developers.openai.com/api/reference/resources/images/methods/generate) · [Edits API](https://developers.openai.com/api/reference/resources/images/methods/edit)

For a single owner-operated online test, connect a key in **OpenAI setup** for the session. Set a small local allowance and confirm the account’s own usage controls. In **Create Artwork → Online AI**, choose one small Draft square, type a short public description, and skip reference uploads. Review the estimated cost and submit once. Open the result as an editable drawing, check it appears in history, and compare the account’s usage. If it fails or is canceled, check usage before trying again. Keep the key in the local session.

Save, export, recovery, and package tests reviewed atomic replacement, bounds, truncated payloads, paths, hashes, versions, identities and missing sources. The package generator stages only application source and declared resources. Backups include registered art, organization, applicable project palettes and export settings. Device-level preferences, API credentials, and installed AI remain local and are preserved by the installation-folder update procedure. The remaining verification bounds are summarized in the [V1 release notes](v1-release-notes.md).

## Reproduce verification

```powershell
$g = Resolve-Path '.tools/Godot_v4.5.2-stable_win64_console.exe'
foreach ($pass in @('1','2','3','4','4b','5','6','7','8','9','10')) {
    & $g --headless --path . --script "res://tests/pass_$pass.gd"
    if ($LASTEXITCODE) { throw "Pass $pass failed" }
}
$photo = Resolve-Path 'build/pass-10-tools/clementine-moon.jpg'
foreach ($screen in @('1440x900','980x685')) {
    & $g --path . --resolution $screen --script res://tests/pass_10.gd -- --desktop --photo $photo
}
$offline = Resolve-Path 'build/offline-ai-validation'
$models = Join-Path $offline 'store'
& $g --path . --resolution 1440x900 --script res://tests/pass_9.gd -- --desktop --real --large --model-dir $models
& $g --path . --resolution 980x685 --script res://tests/pass_9.gd -- --desktop --real --model-dir $models
& $g --headless --path . --script res://tests/pass_4b.gd -- --real --model sdxl --one-picture --model-dir $models --install-from "$offline/packages"
& $g --headless --path . --script res://tests/pass_4b.gd -- --real --model sd15 --backend cpu --one-picture --model-dir "$offline/cpu-store" --install-from "$offline/packages"
& ./tools/build_windows.ps1
```

Supply a JPEG to `--photo` for the additional five photo checks. The complete headless run passed 1,142 checks with the NASA fixture. Pass 10 contributed 42 checks and passed 43 at each desktop size, including a check that the recovery chooser’s buttons fit. Desktop Passes 5–8 each passed at 1,440 × 900 and 980 × 685, with 119, 251, 98, and 219 checks per size. The two Pass 9 desktop runs passed 152 and 141 checks. One earlier normal-size Pass 6 run printed a shutdown resource warning after its checks. The run completed successfully.

The [Pass 9 consumer commands](pass-9-completion.md#commands) were repeated on `build/pass-9-9903a7b1c1`. The independent tools were `tests/verify_artwork_package.py`, `tests/verify_animated_png.py`, `tests/pass_9_browser.mjs`, and `tests/pass_9_godot.gd` in a distinct project. Raw inference used `tests/windows_offline_verification.py` with the approved runtime, specified devices, and local models. Generated probes, install folders, logs, test artwork, and model weights stay outside Git. The release verification receipt beside the ZIP records the exact published main commit.
