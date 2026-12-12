# Pixel Art Studio 1.8.0 | Fitting and visual browsing

Developer verification, 12 December 2026. Ready for comprehensive owner testing. The outstanding Windows shutdown issue is described below. No later feature work or external integration is included.

| Release record | Value |
| --- | --- |
| Repository and branch | `Revty79/serrian-tide-pixel-art-studio` on `main` |
| Reviewed start and fetched remote before publication | `2534c8e7f40f9ec69566f5bee0cc5335eb62e4da` |
| Ending implementation, tests and guides | `8548715fee3c520f024b8947356a5d0e0302d275` |
| Delivery record | The following documentation-only commit adds this report and screenshots. Its identifier is in the delivery message and can be read with `git log -1 --format=%H -- docs/v18-fitting-completion.md` at delivery. |
| Desktop file | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.0 - Portable.zip` |
| Archive | 176,122,616 bytes, 3,177 entries, all CRCs checked by reading the Desktop copy |
| SHA-256 | `56D36EDE95CAB2E341A6C8AAEE647AF20ABCE5E5B30A624B798FD1ED237E0317` |
| Extracted EXE | Windows x64 1.8.0.0, SHA-256 `4D109F41085215043483A0D08CB0E9D257C97C7DF2B968A949B3C29C71433B8D` |
| Extracted PCK | SHA-256 `495504E50E6263BCEEE74E13D2DB752B046EF4EF8A682501E332D9609CAB3F26` |
| Verified environment | Windows, Godot 4.5.2.stable.official.6ce3de25a, GDScript, OpenGL Compatibility, AMD Radeon RX 6600 |

The staged 101 GDScript files, main scene, project settings and export presets matched the release workspace byte for byte. The package includes the existing licensed local pose runtime. The app and package are independent of the website, Atlas, RPG Creator and paid generation. Tests used isolated artwork folders, generated practice artwork, synthetic account data and previously licensed local pose input. No personal files or credits were needed. No service was deployed.

[Getting started](equipment-and-gallery.md) · [Editable formats and limits](anatomy-formats.md) · [Separate PNG and timing format](artwork-export-formats.md) · [Windows update guide](windows-install-and-update.md)

## What the fitting tools do

**Fit to character** is in the main bar and in the movable drawing workflow. Choose **Prepare equipment for reuse** to work from the current drawing or add pictures. A practice courier is identified as an example when no suitable body is open. The preview compares a working copy with the body or source piece. It provides manual joint marks, placement, angle, size, side, filtering, overlap, visibility, tint, replacement, undo, redo and resets. Keeping the result, saving a piece, saving the set and saving a fitted character are separate actions. A new name makes an independent variation.

The same fitting room reads the current drawing, Original Character, Fashion Studio, Equipment Studio artwork, movable character or selected Animation Studio or Character Production frame when available. Other studios can supply a saved drawing, collection, reusable piece, assembly or picture. Imported and generated drawings use the same pixels. **Add layers** separates visible layers. The ordinary import of a composite keeps it as a single piece. Use the gallery or library to open the resulting files.

The optional fitting profile travels with the movable drawing. It uses the existing skeleton, named joints, connected body layers, view, standing alignment, body family and editable size percentages. Available joints and layers define the usable anatomy. The covered area is an editable description for overlap review. Human, Fantasy humanoid, Quadruped, Winged and Custom are starting skeletons. Users can name families and kinds of equipment, add joints and supply any view. Suggestions use common names, the first reusable attachment where present, and joint identifiers or matching labels. Review ambiguous sides and names.

| Method | What the studio calculates | Limits and corrections |
| --- | --- | --- |
| Rigid | Maps a chosen pivot to a joint and follows its transform with uniform scaling. | Fit the grip or other contact point once. Side conflicts on named left and right limbs are flagged. |
| Fitted | Centers and sizes against the visible bounds of connected body artwork. Uses landmark estimates if those measurements are absent. | The shape control limits relative height distortion. Extreme automatic factors outside 0.2–5 use original scale with a warning. Width and height remain adjustable. |
| Flexible | Measures the limb, aligns a downward strip, and samples the original pixels through the existing two-joint bend. | One bend per piece. Use separate sleeves and legs, with a connected child joint. Choose sharp or smooth sampling. |
| Loose | Follows its attachment and adds the piece's own swing angle to a pose. | Separate panels can move independently. There is no cloth simulation or collision solver. |

The visible result is regenerated from source pixels. The studio flags missing views, anatomy or attachment conflicts, repeated region and joint combinations, unsupported bends, canvas overflow and resource limits. The artist decides whether edges, gaps and coverage look right. An area label does not cut pixels from the body. The user sets the order relative to near and far body layers. There is no automatic depth reconstruction or changing occlusion solver.

Saved corrections can target one character and view, family, family and view, or a painted-height range for that family and view. This supplies a size range. Arbitrary multi-measurement constraints are outside the implementation. Character identity is local to the saved fitting data. A piece can hold explicit front, back, side, diagonal and custom views. Changing the name selects the matching item pixels. The body still needs corresponding artwork. Mirroring requires a matching opposite name and **I approve this mirror**. Missing artwork stays missing. Existing clothed 3D items can be rendered alone into a 2D view. Multi-section meshes may need manual separation and pivot placement.

## Motion, storage and export

- `equipment_fit.gd` proposes transforms and renders into existing drawing layers. `fitting_room.gd` owns the temporary review. `equipment_motion.gd` restores and refits copies and writes separate output. No additional animation engine, project database or online provider was added.
- A version 1 `.pixelfit` contains independent cropped pixels, pivots, directions, metadata and rules. It is limited to 1,900,000 bytes, 16 views per piece and 32 corrections per piece. The movable drawing's existing 2 MiB header holds the optional profile and pieces. Body and equipment together must fit 32 layers. Do not assume a detailed 4,096-square outfit will fit. See the [pixel and storage budgets](anatomy-formats.md).
- A 2D movement can embed a checksummed `.pixelrig` snapshot in `.pixelmotion` and store each frame's joint angles. Manual poses, locally estimated poses and in-betweens use the same drawing renderer. **Refit movement copy** reapplies saved poses to an independent variation. **Continue posing this movement** restores the rig. Saving a changed item alone cannot change an already captured frame. Source replacement is a deliberate preview and keep or save action. The studio does not watch source files for updates.
- The view, canvas and joints must match. Missing poses, direct picture edits, added piece animations and conflicting links can prevent whole-movement refitting. Refit the original capture or correct a separate copy manually. Flat frames support marking and **Keep on frame copy**. They cannot reliably follow a hidden skeleton. Saved 3D raster frames retain the earlier 3D workflow. Use its separate movement plan to render again.
- The existing movement and undo budgets still apply. A stored rig counts toward compressed project memory. Whole-project scaling refuses an embedded rig. The user can scale a separate source before capture. Older projects need no migration. Keep originals when exchanging work with older editors that may drop unfamiliar fields.
- Export writes one selected view and movement, or a single equipped still. Enabled frames, timing, origin, ground and canvas match across base, visible pieces, combined frames and sheets. `equipment.json` version 1 records parts, attachments and the back-to-front order. Whole back and front pieces can surround the body. A single base image cannot reproduce a body part interleaved through a piece. The separate exporter rejects that case and failures of exact recomposition. Use combined animation export for those cases. The format is generic. Only the documented independent consumer cases have been checked.

## Shared gallery and entry-point audit

The common `Studio._choose_file` sends artwork open and multi-select requests to `artwork_browser.gd` according to the calling workflow's filter. It returns the existing selection signals. `gallery_reader.gd` uses the shared readers, GIF decoder and motion renderer. `gallery_preview.gd` handles visual inspection. The 3D renderer runs in the scene on the main thread. The filename picker remains available through **By filename…**. Save dialogs, export destinations, folder scans, backup packages, sheet timing JSON, provider configuration and runtime installation keep their standard choosers.

| Entry point | Gallery use |
| --- | --- |
| Welcome, Open saved work, File and Draw Artwork | Open an editable file, saved character, movement, collection, pose, fit or picture. Import a still into Draw Artwork. |
| Create Artwork and picture conversion | Select a local reference or conversion source through the shared picture chooser. Returned results and Creation History keep their existing local previews. |
| Original Character and Fashion Studio | Open their saved character formats. The fitting room can also use the current character. Built-in parts and current layers stay in their existing visual controls. |
| Character Production | Open a character movement project, pick starting artwork, approve a primary or directional reference, or choose a still for local finishing. |
| Animation Studio, sprite guide, references and game preview | Open movements, editable art, approved drawings, stills, GIFs, reference pictures, sprite sheets and supported preview backgrounds. Sprite sheet layout JSON is selected separately. |
| Anatomy & Pose Studio | Open a 3D character, movable drawing, pose or appearance. Pick a picture for local pose review, art to make movable, a reusable piece or skeleton template. The in-app pose shelf keeps its existing previews. |
| Fit to character | Choose a character, several items, an outfit, layers, replacement art or another view. |
| Equipment and Creature studios | The common specialty actions open collections, pictures or sketches and reusable artwork. Equipment Studio can offer its current drawing for preparation. |
| Terrain, Tileset and Connected Sections | Open a collection, image, tile sheet, matching tile animation, notes collection or separately edited section as applicable. |
| Building, Object, Effects, Icon & Interface | The same specialty collection, picture, sketch and editable replacement actions are filtered by workspace. |
| Reusable artwork | Import portable pieces or assemblies, or browse folders to place one. The existing indexed visual shelf and its placement previews remain. |
| Artwork Library | Add multiple files or locate a moved file. The library's own grid, index, organization and direct open actions remain. The shared gallery can also display indexed files, projects, collections, favorites, recent entries and reusable pieces. |

This is a code-path audit plus representative desktop selections. It does not establish a human walkthrough of every action in every workspace. Existing visual selections of in-memory assets, current layers, history results and direct recent links do not reopen a file browser. Contexts retain their supported extensions. GIF is available through Welcome and animation import. WebP support is for supported still images. Some specialty and directional actions request PNG or JPEG only.

**Navigation and storage.** Start in the thumbnail grid. Choose a folder or drive, use the address field, parent, back, forward, refresh or **Artwork** to return home. Search the current location by name, filter by type, and sort by name, newest or type. Recent artwork sorts by recency. Keyboard focus, Enter and ordinary button activation are available. Multi-selection is page-local. `gallery.cfg` lives in the current profile's data folder. A hash of workspace and chooser title separates location, view, size and sorting preferences. Actions using the same title in the same workspace share these settings. Favorites and recent paths are local. The gallery also reads existing library information. No thumbnail files are added to the installation, artwork or Git.

**Preview scope.** Checkers reveal transparency. The selected preview supports zoom, pan, fit and 1:1 for actual still pixels. Available details include the location, kind, dimensions, view, attachments or equipment labels, movement names and selected movement's enabled frame count and duration. Play previews that movement or a supported GIF. Large timelines may show an explicitly shortened preview. A character with no movement can show the approved picture. Collections show a representative drawing and outfits show a contact sheet. Sprite sheets with a matching timing file are identified, while an unmarked grid or animated PNG opens as a still preview. A saved 3D pose can use the default model. A 2D pose without its matching drawing, a skeleton without artwork, invalid inputs and files above 64 MiB get an explanation or a file icon. An overview, reduced animation or 3D render cannot provide source-pixel inspection of every component.

**Resource limits.** A background job reads one location without recursion and skips links. Scans stop at 20,000 matching files and folders. The gallery creates 60 cards per page, prioritizes the selected preview, prepares intersecting cards and keeps up to 96 thumbnail textures at up to 160 pixels per side. That count excludes active cards, full selected artwork, decoder buffers and renderer memory. Folder changes signal cancellation. Job identity and file stamps discard stale results. An in-progress native decode can finish before cancellation. Visible stamps are rechecked roughly every two idle seconds. Use Refresh if the file size and modification time both stay the same. The animation preview scales playback pictures to 256 pixels and limits the amount it renders from large source frames. Search and sorting operate on the retrieved location. No claim is made about arbitrary network drives, all corrupt inputs, or smooth browsing at the maximum limit.

## Evidence from the extracted release

| Test | Observed result |
| --- | --- |
| Equipment and gallery, both desktops | 98 checks each, zero failures and exit 0 in each of two rounds. The final external test script also supports a sized headless popup and waits for a temporary fixture to be movable. |
| Automatic fit | Saved a helmet, then used that file and a shirt on two courier bodies. Making head and torso artwork 10 pixels wider and 4 taller changed measured anchors and automatic scale. The second render contained visible pixels. A seven-pixel helmet correction applied only to its character, survived reopening and could be undone and redone. |
| Pose and animation | The 12 pieces were helmet, shirt, right-hand prop, left shield, both boots, right wristband, left glove, right sleeve, left trouser leg, waist armor and cape. Each changed position or pixels with the articulated pose. Elbow-only and knee-only tests changed the flexible pixels. A real local posture estimate transferred to the equipped joints. The existing 3D renderer isolated a helmet and generated its side view. |
| Reuse and handling gaps | Checked behind and foreground ordering, hiding a piece, a missing diagonal, selection of an explicitly supplied alternate view, a different family, missing joint, refusal to overwrite and the layer limit. The alternate-view test used a distinct synthetic item. It does not grade the appearance of a complete multi-view outfit. |
| Walking and replacement | Four manually specified walk stages plus three interpolated pictures produced seven timed frames. An in-between matched a fresh posed render. Reopened the self-contained movement, substituted different helmet pixels while retaining the pose, refitted through the UI, saved a variation, continued posing and inserted another in-between. |
| Independent layer comparison | Pillow read 14 aligned sheets and 98 frame files per export. Every sheet crop equaled its separate frame. Compositing in the recorded order matched all seven combined RGBA frames exactly. Canvas 100 × 124, origin (49, 110), ground 110, Front, Courier walk, six 110 ms pictures and one 175 ms picture. |
| Browsing and preservation | Tested an unindexed folder, rapid location changes, grid and list, type and text filters, favorites, recent files, projects, collections, remembered options, enlarged preview and playback, a corrupt PNG, refresh after replacement, and a missing file. Opened drawings and animation, loaded an outfit, chose a directional reference and supplied a pose picture. All seven tracked gallery source hashes and the earlier character and helmet hashes stayed unchanged. |
| Additional format test | 11 of 11 thumbnail and detail pairs passed with unchanged bytes. Used earlier test fixtures for Original Character, Fashion Studio, reusable piece, assembly, specialty collection, layered drawing and multi-frame GIF, plus an equipped movement, rig, outfit and a PNG sheet with companion. |
| Internet disabled | Used a Windows AppContainer with zero capabilities and the identical extracted EXE and PCK. 90 headless checks passed with exit 0. This included fitting, walking, refitting, layer export and gallery interaction. It excluded the GPU-dependent 3D tests and real photo detection. No credit or provider was used. |
| Older settings and approval conflicts | 18 checks passed at each size. A saved project without preparation retained its guides when Character Settings was accepted. Its visible master supplied standing height. Scaling a non-rigged movement to 75% updated standing size and kept approved pixels. Both original and other approved file paths triggered recovery into Draw Artwork. A new editable copy reopened after each conflict without silently approving it. Both protected hashes were unchanged. |
| Previous anatomy workflows | 65 compact and 66 large checks with exit 0, including real CPU pose recognition, 2D and 3D capture, playback, in-betweens, editing, directional movement and the large render. Independent decoding confirmed three different transparent pictures, continuous looping and 110, 110, 175 ms in all four APNGs. The normal window-close test saved two pictures in each mode and exited 0. |
| Upgrade and conversion | 1.7.0 seeded seven checks and 1.8.0 passed eight. The shared synthetic upgrade profile preserved an editable drawing, approved artwork, two movements, protected credential, allowance, usage, guidance, recent file, prompt and history pixels. Packaged conversion passed 16 checks on the established 793 × 426 reference. |

## Measurements

These are single-machine observations from development runs. The folder had 1,005 files. It held 1,000 copies cycling through seven test inputs, four named samples and a deliberately corrupt picture. It was on local storage. It was not a thousand unrelated high-resolution projects. The first interval starts at navigating to the folder and ends when 1,005 rows and three cached icons are present. The longer interval is cumulative from the same start through scripted navigation, playback, searching, selection, reopening and 13 advances to later pages. It is not a per-page delay. Peak cached thumbnail count was 96 with 60 cards on a page in every row.

| Run | First three icons | Through page checks | Four captures and three in-betweens | Memory evidence |
| --- | ---: | ---: | ---: | --- |
| Extracted 980 × 685 | 140 ms | 4,323 ms | 101 ms | Release counters unavailable |
| Extracted 1440 × 900 | 160 ms | 7,257 ms | 101 ms | Release counters unavailable |
| Source 980 × 685 | 163 ms | 4,246 ms | 113 ms | Godot tracked +6,490,988 bytes initially and +8,073,212 later. Suite peak 253,381,821 bytes |
| Source 1440 × 900 | 160 ms | 7,544 ms | 115 ms | Godot tracked +6,501,932 bytes initially and +8,088,208 later. Suite peak 253,380,321 bytes |
| Network-disabled headless release | 230 ms | 4,041 ms | 172 ms | Windows peak working set 177.7 MiB, process elapsed 10.99 s |

Release allocation counters returned zero. The source delta includes other UI and test activity. Neither value measures total GPU use. Timings include differences in desktop load. The extracted anatomy runs measured local CPU recognition at 2,345 and 2,097 ms, the 48-picture directional render at 1,616 and 1,608 ms, and one 4,096-square render at 95 ms in the larger window. That render does not establish a large multilayer outfit or motion capacity.

## Screenshots from the exact Desktop archive

| Screen | Compact | Large |
| --- | --- | --- |
| Character and proposed outfit | [980 × 685](screenshots/v18-fitting/980x685-fitting.png) | [1440 × 900](screenshots/v18-fitting/1440x900-fitting.png) |
| Equipped walk playback | [980 × 685](screenshots/v18-fitting/980x685-walk.png) | [1440 × 900](screenshots/v18-fitting/1440x900-walk.png) |
| Outside the library | [980 × 685](screenshots/v18-fitting/980x685-gallery.png) | [1440 × 900](screenshots/v18-fitting/1440x900-gallery.png) |
| Filtered list | [980 × 685](screenshots/v18-fitting/980x685-list.png) | [1440 × 900](screenshots/v18-fitting/1440x900-list.png) |
| Playing a saved movement | [980 × 685](screenshots/v18-fitting/980x685-animation-preview.png) | [1440 × 900](screenshots/v18-fitting/1440x900-animation-preview.png) |

![Compact fitting preview with a practice courier and overlap warnings](screenshots/v18-fitting/980x685-fitting.png)

![Gallery with checkerboard preview and 1,005 entries](screenshots/v18-fitting/980x685-gallery.png)

## Commands and scope

The [README regression block](../README.md#verify-the-studio) lists the existing suites. Temporary local wrappers ran its Godot commands with the matching Windows executable and captured exit codes, logs and screenshots outside Git. Each invocation had a new testing home, output directory and receipt directory. The upgrade pair intentionally shared one synthetic profile. The following shows the commands and argument patterns with representative output paths. Use new paths when repeating.

```powershell
git fetch origin main
git rev-parse HEAD origin/main
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3 -- --testing-profile --artwork-home "$PWD/build/v18/release-boot/home"
# Repeat the README scripts using their stated --headless or --resolution options
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path . --resolution 1440x900 --script res://tests/pass_6.gd -- --testing-profile --artwork-home "$run/home" --output-dir $run --receipt $run --reference "$PWD/build/anatomy/licensed-reference.jpg" --pose-runtime "$PWD/build/anatomy/Pose recognition"
python -B tests/v15_index_cleanup.py
node tests/pass_9_browser.mjs build/pass-9-b90d6da5f1
node tests/v16_export_browser.mjs build/v18/integrated/v2_character_continuity_1440x900
python -B tests/verify_artwork_package.py portable build/pass-9-b90d6da5f1/bracken.pixelpack
python -B tests/verify_artwork_package.py atlas build/pass-9-b90d6da5f1/atlas/atlas-manifest.json
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path build/pass-9-b90d6da5f1/godot --rendering-method gl_compatibility --script res://pass_9_godot.gd -- --testing-profile --artwork-home "$PWD/build/v18/consumer/home"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"
$zip = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Pixel Art Studio 1.8.0 - Portable.zip'
Get-FileHash -LiteralPath $zip -Algorithm SHA256
```

The isolated Godot consumer used the existing `tests/pass_9_godot.gd` in the exported folder with a minimal Godot project. The Desktop archive was checked with Python `zipfile.ZipFile.testzip()` and extracted to `build/v18/exact/portable`. These tests use scripts outside the archive and the shipped EXE and PCK. The Windows runner waited for the process exit as well as reading the application log.

```powershell
$exe = "$PWD/build/v18/exact/portable"
$run = "$PWD/build/v18/exact/final-980x685"
& "$exe/Pixel Art Studio.exe" --path $exe --log-file "$run/application.log" --resolution 980x685 --script "$PWD/tests/v18_fitting.gd" -- --testing-profile --artwork-home "$run/artwork-home" --receipt $run --picture "$PWD/build/v2-conversion-fixtures/world-793x426.png" --reference "$PWD/build/anatomy/licensed-reference.jpg"
python -B tests/verify_equipment.py build/v18/exact/final-980x685/aligned build/v18/exact/final-1440x900/aligned
python -B tests/verify_animated_png.py build/v18/exact/anatomy-980x685/2D-animated.png --durations 110 110 175
```

- Also ran `v18_fitting.gd` at 1440 × 900, `v18_alignment.gd` at both sizes, and `v18_gallery_formats.gd` headless with `--samples build/v18/samples` resolved to an absolute path. Sources for that folder came from isolated Pass 2, 9, 10, V1.3, V1.7 and V1.8 outputs. The additional GIF was synthetic. The same APNG check covered both modes at both resolutions.
- Ran `v17_anatomy.gd` at both sizes with the licensed photograph and `--large` on the large run. Used `v17_native_close.gd --render`, `v2_windows_package.gd` with the map, and `v16_profile_upgrade.gd` first with `--seed-existing --version 1.7.0` on the previous release and then `--version 1.8.0` on this one.
- For offline verification a temporary copy of `tests/windows_offline_verification.py` used a separate program directory, per-container temporary paths and log collection. It launched the hash-matched app with `--headless --path <box> --log-file @OUTPUT@/receipt-v18b.log --script <box>/v18_fitting.gd -- --testing-profile --artwork-home @OUTPUT@/home --receipt @OUTPUT@/test`. The Windows token reported AppContainer true and capabilities zero. The desktop package and personal profile were untouched by that check.

## Source regression and unresolved shutdown defect

The startup check and the isolated index-cleanup tests passed. The existing browser consumers for Pass 9 and V1.6 passed. Independent package validation read nine portable files and the generic atlas output with ten PNGs and three tiles. The separate Godot project loaded the exported two-direction animation with three and two frames and origin (36, 48).

The full README regression list comprised 18 headless and 22 desktop invocations. Each run covered Passes 1–10, including 4B, plus the V2 conversion, learning, animation, game sprite, production, continuity and anatomy suites in their documented configurations. The first integrated run recorded 4,246 successful assertions, zero failed assertions and two abnormal process exits. Pass 6 at 1440 × 900 and Pass 10 at 980 × 685 exited with `0xC0000005` after 251 and 38 checks respectively. Both also had successful repeats. An intermediate compact V1.6 run did the same after 121 successful checks, and a subsequent run exited cleanly. Early development runs also showed shutdown faults including Pass 9. A preliminary run while integration was incomplete was discarded.

The final complete run against the shipped source again reported **4,246 checks with zero assertion failures**. Of 40 processes, 37 exited normally and three ended in the same Windows access violation after the test summary. All three repeated in fresh homes with 383 checks, zero failures and normal exits.

| Final run affected command | Checks before shutdown | Separate repeat |
| --- | ---: | --- |
| `pass_8.gd --headless` | 193 | Exit 0 |
| `v2_animation_workflows.gd` at 1440 × 900 | 77 | Exit 0 |
| `v2_character_continuity.gd --headless` | 113 | Exit 0 |

The [V1.7 extended Windows shutdown defect](v17-anatomy-completion.md) remains open. Shared icon, font, demonstration and anatomy resources now have explicit lifecycle handling. Ordinary window close and the packaged anatomy and fitting walkthroughs in 1.8 exited cleanly. The intermittent native fault after other suites prevents a general stability claim. To reproduce, repeat the affected README commands in new profiles, keep the full log through process termination and check the exit code after the assertion summary. The crash logs showed native backtraces without useful symbols. They do not identify a verified root cause. The older 1.7 upgrade seeding process also emitted resource-leak diagnostics at shutdown.

### Failed attempts and corrections

- The first Windows export crashed after writing the PCK. A new staging run with the same build command completed successfully. Only the successful ZIP was copied. A preliminary archive check incorrectly treated runtime package configuration files as artwork settings. The final check distinguished those dependencies from user configuration, logs, bytecode and caches.
- The package conversion script has a fixed map-size expectation. Supplying a smaller character picture caused two assertion failures. The unmodified test passed with the correct 793 × 426 fixture. The initial independent atlas verifier invocation used the directory instead of its manifest. The corrected command above passed.
- The first isolated headless gallery trial exposed one visible card in the virtual popup and timed out waiting for three. The missing-file scenario also lost the gallery and the process faulted before a complete result. The external test now sizes the headless popup and waits for the worker before moving its own temporary file and checking the old path. The same 90 headless checks then completed under isolation. The desktop application binaries did not change for those test fixes.
- Provider regressions used simulations and local fixtures. The pose tests used a real local CPU model. No live paid generation, account authentication, arbitrary hardware qualification or human usability study was performed.

## Owner testing boundary

1. Start from a fresh extraction using the [Windows instructions](windows-install-and-update.md). Confirm that existing drawings, movements, references, local history and library organization remain easy to find. Work on copies.
2. Find a familiar picture without using its filename. Try another drive, a personal project, favorites and a saved animation. Check both compact and large layouts, readability, zoom, playback, keyboard access and whether the right location returns.
3. Try the same helmet and shirt on two of your own compatible characters and a deliberately incompatible one. Inspect silhouette, proportions, markings, asymmetry and seams. Check the saved adjustments after reopening. Verify that declining a replacement leaves the character alone.
4. Capture a movement with near and far limbs, change an outfit after reopening, and inspect hand, foot and wrist placement and bends at actual size. Test a missing view, a supplied alternate and a flattened frame. Assess whether the limits and recovery choices are clear to someone new to drawing.
5. Check combined and separate output in the intended independent consumer, especially translucent edges and changing overlap. Review scale and approved reference protection on copies of older projects. During longer sessions, verify save, reopen and window close and record any unexpected shutdown.

These are acceptance questions for the owner. The synthetic artwork and automated control actions establish the tested behavior only. They cannot establish artistic quality, universal compatibility or beginner usability. Development stops here pending owner testing.
