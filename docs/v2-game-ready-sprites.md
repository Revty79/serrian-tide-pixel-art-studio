# Pixel Art Studio 1.4.0 verification and delivery

Verified on December 8, 2026. The application and its fixtures are in implementation commit [`7f1377f264f944c13a34f024d1743a4eda822b01`](https://github.com/Revty79/serrian-tide-pixel-art-studio/commit/7f1377f264f944c13a34f024d1743a4eda822b01). This receipt and its desktop captures are the documentation commit on [`main`](https://github.com/Revty79/serrian-tide-pixel-art-studio/tree/main). The source used by the Windows build was checked against the implementation commit.

## What changed

| Finding from the owner workflow | Change |
| --- | --- |
| JPEG loading used the stored pixel order. The image and upload stayed sideways when the phone used an EXIF rotation or mirror flag. | The shared loader applies all eight JPEG orientation values before the picture reaches preview, conversion, or upload. Manual rotate and flip adjust the reference copy. The original file stays intact. [CIPA Exif specification](https://www.cipa.jp/std/documents/e/CIPA_DC-008-Translation-2016-E.pdf#page=40) |
| Starting a whole movement set finished width and height to 128. The provider's returned GIF screen was independent of that 128-square default. | The approved drawing, deliberate finished size, optional intended display size, and provider dimensions remain separate. The 64 × 128 fixture went from the approved drawing through request planning, GIF preview, local finishing, and `.pixelmotion` reopening. The simulated provider returned 512 × 512 pixels. |
| The arrival notice displayed text. The decoder ran when the user chose the later import review. | A returned GIF opens with its first artwork frame, reference, seek bar, and Play/Pause. Actual timing and loop information appear alongside the requested settings. The same decoded frames go to the finishing screen. History restores the source, preview, and original bytes locally. |
| The old finishing dialog used a single fixed background tolerance. Width-and-height fitting used the full source or the union of remaining opaque pixels. Near-white fringes and unrelated dots could leave extra room around the figure. | Still and moving artwork share edge-connected or global color removal, a color picker, protection, tolerance, halo cleanup, and adjustable preview backgrounds. Finishing then uses one crop and nearest-pixel transform across the chosen pictures. The user can match visible character size, align to a ground row and center, and change the origin. The app flags potential clipping before keeping a copy. |
| The walking preset relied on a broad motion description and a frame count. Position and appearance instructions supplied too little detail to confirm a full gait. | The eight-stage walking plan covers both contacts, transfers, passes, opposite arms, and the return to the first pose. Users can edit stages and the full instructions before approval. Character preservation options guide the request. Review shows the actual pictures and timings beside a user-led checklist. |
| A second AI movement usually opened a separate project. | An animation can embed a copy of the independently editable approved character. A new movement can be kept in the existing project at the same dimensions and shared guides. Names, directions, playback, and timing remain independently editable. A repair targets one specific picture, can use the approved character and neighboring pictures when the provider permits, and keeps the whole-pose confirmation. |

## Example artwork and desktop walkthroughs

The [approved 64 × 128 courier](../tests/fixtures/v14/approved-courier.png), the [original white-background image](../tests/fixtures/v14/white-background.png), and the [cleaned source](screenshots/v2-game-sprites/04-cleaned-source.png) are original, synthetic development artwork. The figure has an asymmetric satchel and enclosed white markings. Cleanup removed exterior gray bands several source pixels wide and preserved the protected and enclosed test details. The [finish preview](screenshots/v2-game-sprites/02-background-and-scale.jpg) shows the returned 512 × 512 image alongside its 64 × 128 copy. In the first finished picture, the visible 40 × 104 sprite matches the approved character's visible 40 × 104 bounds at a shared scale of 33.3 percent.

The movement examples include the [complete eight-picture walking fixture](../tests/fixtures/v14/complete-walk.gif), the [one-sided and drifting example](../tests/fixtures/v14/one-sided-walk.gif), and the [jump with deliberate height changes](../tests/fixtures/v14/jump-and-drift.gif). The [compact contact sheet](screenshots/v2-game-sprites/03-compact-movement-review.jpg) shows measured bounds, frame timings, and the seam from last to first. The suite gave the second fixture movement a different name and direction to verify file structure and independent timing. Its pixels remain synthetic walk artwork. The [returned preview](screenshots/v2-game-sprites/01-returned-gif.jpg) shows a labeled simulated provider response.

The Windows suite exercised preview, playback, local History recovery, cleanup, matching the reference, acceptance, save, reopen, export, single-picture repair preparation, and appending the next movement. The finishing and review actions were checked in each window size. The packaged EXE also opened normally without a test script and created an isolated local workspace.

## Verification results

| Check | Observed result |
| --- | --- |
| Previous headless suites, passes 1 through 10 including 4B and V2 refinements 1 through 3 | 1,333 checks, zero failures across 14 suites |
| V1.4 source headless | 78 checks, zero failures |
| V1.4 source desktop at 1440 × 900 and 980 × 685 | 78 checks at each size, zero failures |
| Exact extracted Windows release at 1440 × 900 and 980 × 685 | 78 checks at each size, zero failures |
| Installed SD1.5 desktop workflow regression using Vulkan on the Radeon RX 6600 | 21 checks, zero failures. One real local 512 × 512 generation took 15.74 seconds. The drawing remained usable, and the online ledger stayed unchanged. This host regression used its normal operating-system network settings. The zero-network runtime verification is documented in [Pass 4B](pass-4b-completion.md). |
| GIF, local tools, and billing | Simulated online requests required explicit approval. Playback, reopening, trimming, cleaning, scaling, editing, saving, and exporting added no simulated request or usage entry. No developer request used live OpenAI credits. |

Tests ran in Windows 11 Home build 26300 on a Ryzen 5 5600G, Radeon RX 6600, and 31.4 GiB of RAM. On the two extracted release runs, a batch of still comparisons plus finishing took 2.04–2.19 seconds. Finishing eight 512 × 512 pictures with an intentionally moving figure into 64 × 128 took 2.57–2.69 seconds. The Godot editor runtime reported a 109.9 MiB tracked peak headless and 117.7 MiB in the source desktop walkthroughs, including app startup, fixtures, and editing. These are tracked allocations for the whole suite. The release template reports zero for that debug allocation monitor.

## Decisions, limits, and remaining verification

- The developer chose the neutral courier, the preset wording and initial cleanup settings, the contact-sheet arrangement, and the location of the commands in the existing workspaces. No permanent character shape, style rules, or game naming scheme was established.
- The selected finishing scope produces an independent editable copy from its rendered pictures. Source layers and saved artwork stay in the source project. An imported GIF contains raster pictures and does not contain hidden layers for body parts. Files retain the embedded approved picture while the original layered drawing remains a separate edit source.
- Finishing protects a shared rectangular region or a chosen color. Detailed restoration can be done in Draw Artwork using the original and the separate finished copy. Broad color removal and strong halo settings can remove legitimate exposed colors. Bounded memory, frame count, and pixel limits still apply. At large sizes, the contact sheet uses smaller preview pixels for measured comparisons and says so.
- Existing manual movement mirroring remains available. No automatic mirrored-step completion was added because it can move a weapon, swap clothing details, or reverse lighting. The app measures repeated pixels and placement. Whether both legs participate, the subject matches the master, and the loop looks right remain artistic review decisions.
- JPEG EXIF is handled in the shared loader. PNG orientation metadata stays outside this change. Reopening a returned GIF usefully restores the raw source and finished target size. Save the editable copy to retain the applied local pixels and adjustments.
- The owner verified real OpenAI still generation, generation with a reference, and an eight-picture GIF in the previous release. Revised live walking quality, identity, upload-enlargement effectiveness, and background quality are still open for owner testing. No independent beginner usability study was run. All publication and package checks completed.

## Commands

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
foreach ($suite in @('pass_1','pass_2','pass_3','pass_4','pass_4b','pass_5','pass_6','pass_7','pass_8','pass_9','pass_10','v2_picture_conversion','v2_learning_and_sprites','v2_animation_workflows')) {
    & $godot --headless --path . --script "res://tests/$suite.gd" --quit-after 4400
}
& $godot --headless --path . --script res://tests/v2_game_sprites.gd --quit-after 5400
& $godot --path . --resolution 1440x900 --script res://tests/v2_game_sprites.gd --quit-after 5400
& $godot --path . --resolution 980x685 --script res://tests/v2_game_sprites.gd --quit-after 5400
$models = (Resolve-Path 'build/offline-ai-validation/store').Path
& $godot --headless --path . --script res://tests/pass_4b.gd -- --real --model sd15 --one-picture --model-dir $models
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1
```

For the extracted EXE, launch normally first. To repeat the checks, use `--resolution 1440x900` and `--resolution 980x685` with `--script <absolute path to tests/v2_game_sprites.gd> -- --fixtures <absolute path to tests/fixtures/v14> --receipt <isolated output folder>`. The harness uses a separate application profile and the embedded release project.

## Package receipt

| Field | Verified value |
| --- | --- |
| Desktop ZIP | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.4.0 - Portable.zip` |
| Size | 35,848,964 bytes |
| SHA-256 | `247A0A15E76187CCD91F0C99448014A28FD2594C9A489C12408EF8C8EA78AAE5` |
| Windows application version | File and product version 1.4.0.0 |
| Archive entries | `Pixel Art Studio.exe`, `Pixel Art Studio.pck`, `Start here.md`, `Godot-LICENSE.txt`, and `Godot-NOTICES.txt` |

The desktop ZIP matched the build byte for byte, and both packaged walkthroughs used that ZIP's extracted executable. The archive contains the application and its notices. Saved artwork, personal settings, credentials, runtime downloads, and model weights stay in separate locations.
