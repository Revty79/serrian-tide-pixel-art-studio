# Pixel Art Studio 1.8.1 | Character preparation and artwork repair

December 12, 2026 · Ready for continued owner testing on Windows. This targeted refinement covers the original A–F assignment and the [G1–G7 offline model review](offline-model-review.md). No later milestone was started.

| Delivery | Record |
| --- | --- |
| Repository | `Revty79/serrian-tide-pixel-art-studio` · `main` |
| Reviewed and fetched starting commit | `8e43ae6f058db4ffad4db97613e79f376607f949` |
| Ending application, guides and tests | `7cc9bddd30974dc0a6f798a68b9fe282a1ec49fa` |
| Delivery commit | The following documentation-only commit contains this report, model findings and screenshots. Its full ID is in the delivery message and is available with `git log -1 --format=%H -- docs/v181-preparation-completion.md` at delivery. |
| Desktop ZIP | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.1 - Portable.zip` |
| Size and integrity | 176,182,456 bytes, 3,177 entries. Read all ZIP entries for CRC verification and extracted the Desktop copy. |
| SHA-256 | `F6BFA3B3C39EDF98AD40EE733010482A5EA8A85CEB721C25A5746264EB52E882` |
| Extracted EXE | 1.8.1.0 Windows x64 · `C574A3E75E26A39F6A0B46FECEB0C2D309E8B3B465016313CCD332E44A923E64` |
| Extracted PCK | `6FD83D9600C85C7DC62AACBB7305BAAD824937732EC035CF23DFA3FA1FC05B01` |
| Engine and rendering | Godot 4.5.2.stable.official.6ce3de25a · GDScript · Compatibility · AMD Radeon RX 6600 |

[Start with the six steps](character-preparation.md) · [Install and update](windows-install-and-update.md) · [Saved formats](anatomy-formats.md) · [Offline model tests, terms and decisions](offline-model-review.md)

## Changes visible to the artist

- **Existing drawings** · Open the visual browser, choose a picture and use **Make this character movable → Guide me through preparation**. The guide works on a draft. Keep reviewed steps, undo corrections and discard the draft after confirmation. Manual controls remain available.
- **Direction** · Character Production passes an available directional master. The guide checks artwork metadata before making a tentative filename or title suggestion. A typed direction is allowed. Unconfirmed views require a choice before capture. Existing saved views remain readable. No image classifier claims to know the direction.
- **Joints** · The local CPU reader proposes visible human landmarks. Mint and amber dots distinguish proposals and remaining positions. The original is left alone. Head, neck, waist and torso positions use approximations. The artist can omit a far side, move individual unlocked dots and change the selection. Hip, knee, ankle, shoulder, elbow and wrist names clarify where each part bends.
- **Separation** · Review matches on named layers or start a color-aware selection from joints on a transparent layer. Connected pixels spread along small color differences before crossing stronger edges. Unseeded islands stay behind. Brush corrections move pixels between parts. Rename, combine or reject proposals. The studio compares the assembled pixels before keeping cropped copies. No repeated scaling of the original is involved.
- **Repair** · A pose comparison finds newly uncovered ink between nearby painted edges. Other vacated edge pixels remain separate. The brush can mark or exclude areas. Preview nearby colors, a single underlying layer or an offset sample of an outline, belt or fabric. A kept patch is a separate layer behind a still receiving layer and follows its joint. It persists when returning to rest, changing pose and opening the saved movement.
- **Build** · **Original Character** offers finished artwork and animation-ready construction. Add pieces from independent drawings, reusable artwork, original brushwork, deliberate copies or a reviewed AI result. Place a far-side piece behind the body. Compare an isolated piece and assembly, hide layers and replace one working layer. Keep clothing as separate artwork and use the existing fit tools. Custom joints still use Set up drawing.
- **Review and history** · Check the current view, missing visible connections, unconnected or hidden artwork, coincident or out-of-bounds joints, stacking conflicts, clipping risk, gaps and fitting issues. The guide warns about hidden profile limbs. The posing workspace shows Undo and Redo with icons, labels and availability. Ctrl+Z and Ctrl+Y were exercised. The active or customized skeleton stays visible. Replacing a skeleton requires confirmation.
- **Files** · The existing `.pixelrig` contains preserved source and working layers, attachment information, order, poses and optional setup metadata. The existing `.pixelmotion` carries resume information with the movement. No competing character, animation or library format was added. No personal drawings, libraries, credentials, AI history or preferences were used as test fixtures.

## Owner scenario and observed evidence

An original synthetic 256 × 512 illustration was painted in the [acceptance script](../tests/v181_preparation.gd), flattened to a single transparent PNG and named “Test Adventurer – Master Left” for the filename test. Its foreground sleeve and hand cover the belt, tunic and trousers. This is a reproduction of the reported problem. The owner's file was never opened.

| Assignment | Actual path and result |
| --- | --- |
| F1–4 | The chooser found the unindexed picture and showed its preview. Left appeared as a suggestion and required confirmation. The packaged pose reader proposed 11 positions with the far side withheld. A scripted elbow correction, position acceptance, undo and manual placement followed. |
| F5–7 | After 12 visible joint positions were supplied, the raw proposal selected 3,116 forearm and 814 hand pixels. These counts describe selections, not accuracy. The script exercised removal, individual rejection, undo and renaming. It then painted artist-specified boundaries for the sleeve, hand, torso, cape and legs. The guide preserved the exact RGBA composite. The test bent the forearm at the elbow by 30° and 60°. |
| F8–11 | At 30° the comparison counted 2,638 enclosed candidates and 92 edge pixels. At 60° it counted 2,795 and 680. The test rejected a first local extension, included selected edges and sampled fabric 34 pixels to the right. It kept a repair behind Hips and exercised undo and redo. Rest matched the original exactly at this stage. On the next 60° bend all **2,626 painted repair pixels** matched their preview. 753 other candidate pixels remained flagged on a fresh comparison. Some edge classifications change after filling. |
| F12–14 | Six near-side limb pieces received independent far-side copies. The script explicitly mirrored the arm pieces, kept the shoes pointing left and adjusted the far joints. Save and reopen preserved the approved direction, repaired layer bytes, bindings, corrected elbow and head attachment. |
| F15 | The Original Character dialog created a new 100 × 124 drawing. Independent practice components were placed on manually fitted joints. A brush detail was added, replaced and undone and redone. A separate saved character and whole-guide cancellation were verified. |
| F16–20 | Four captured walking poses and three intermediate pictures produced a seven-frame cycle. A reusable travel hat was fitted to the head, with original size and a corrected offset for the separate hair. The reopened animation resumed its skeleton and rendered the repair and attachment throughout. An independent reader found moving gold trim, five distinct pictures, exact RGBA matches for all seven sheet cells and a clear eighth cell. |
| F21–25 | Source file SHA-256 and embedded original pixels stayed unchanged. The guide exercised cancellation, preview refusal and history. Empty input, opaque backdrop, failed detection, unnamed artwork, named layers and custom and diagonal views were tested. Both desktop sizes passed, as did isolated local preparation without network capabilities. |

### Actual recognition and its limits

The first attempts at 256 × 512 and on an enlarged copy missed this sprite. A nearest-neighbor reduction to 64 × 128 yielded 11 proposals. The guide now retries at a smaller size when appropriate. An independent comparison found 11 proposals at 64 × 128 and none at 384 × 768. Enlargement alone did not improve this example. The [licensed CC0 photograph](anatomy-licenses.md) yielded 16 proposed positions. Blank input yielded no usable person. These are real reader results. The mapping uses the existing 0.6 visibility threshold and checks for a plausible torso. It cannot infer anatomy hidden by clothing or reconstruct the unseen side.

The garment and limb corrections in this demonstration are **scripted manual choices**. The test does not establish automatic anatomical segmentation, a reliable hidden-limb generator, accurate multi-person handling or a novice's ability to achieve the same result unaided. The gap test cannot know whether an opening is intentional. In particular, an already-transparent hole can require a manual mark. The reviewed pose and brush selection determine what gets repaired.

## Screenshots from the extracted Desktop archive

The following are unmodified desktop captures from the verified executable. The underlying fixtures and generation results stay outside Git.

| Confirm the view | Review detected dots |
| --- | --- |
| [![Suggested Left](screenshots/v181-preparation/01-start.png)](screenshots/v181-preparation/01-start.png) | [![Joint proposals](screenshots/v181-preparation/02-model.png)](screenshots/v181-preparation/02-model.png) |
| Forearm proposal before brush corrections | Opening exposed at the elbow |
| [![Separation](screenshots/v181-preparation/03-separate.png)](screenshots/v181-preparation/03-separate.png) | [![Uncovered clothing](screenshots/v181-preparation/04-gap.png)](screenshots/v181-preparation/04-gap.png) |
| Pattern preview | Return to the bent pose |
| [![Clothing preview](screenshots/v181-preparation/04b-pattern.png)](screenshots/v181-preparation/04b-pattern.png) | [![Persistent layer](screenshots/v181-preparation/05-repair.png)](screenshots/v181-preparation/05-repair.png) |
| Readiness and connections | Building a new layered character |
| [![Check the setup](screenshots/v181-preparation/06-review.png)](screenshots/v181-preparation/06-review.png) | [![Build pieces](screenshots/v181-preparation/08-build.png)](screenshots/v181-preparation/08-build.png) |
| Seven frames at 980 × 685 | Seven frames at 1440 × 900 |
| [![Walk](screenshots/v181-preparation/07-walk.png)](screenshots/v181-preparation/07-walk.png) | [![Large view](screenshots/v181-preparation/09-walk-wide.png)](screenshots/v181-preparation/09-walk-wide.png) |

[Actual local boot result](screenshots/v181-preparation/10-offline-boot.png) · [Actual XL reference edit before local selection](screenshots/v181-preparation/11-offline-repair.png)

## Performance and regression results

Final extracted run, one observation per size. Walk time covers capture and intermediate picture generation. Local extension is the first neighbor preview, before choosing the pattern. Total time includes the reader comparisons, interface, saves and exports.

| Windows desktop | Checks | Side recognition | Separation | Local extension | Walk | Total |
| --- | --- | --- | --- | --- | --- | --- |
| 980 × 685 | 82 passed | 6,558 ms | 93 ms | 20 ms | 153 ms | 20.284 s |
| 1440 × 900 | 82 passed | 6,540 ms | 98 ms | 21 ms | 158 ms | 21.462 s |

The release template returned zero for Godot's static-memory counter. A separate headless AppContainer run of the matching EXE and PCK had a measured 270.8 MiB peak process working set, 6.63 s elapsed and 76 passed checks. It exercised local repair and preparation without the photo comparison. It used zero network capabilities. A source desktop run during development reported a Godot static peak of 181,667,957 bytes. These measurements have different scopes. The guided operation guard is 1,048,576 total pixels and the drawing retains its 32-layer and memory safeguards. The timings apply to the fixtures, with no claim for every permitted size.

- **Source regressions** · Ran the [README list](../README.md#verify-the-studio) during development with per-run test homes, receipts, reference paths and output folders. 18 headless and 22 desktop runs covered 4,246 checks across Passes 1–10, 4B, conversion, learning, animation, sprites, production, continuity and anatomy. Each suite has a passing run. The first 1440 × 900 Pass 6 run missed the Fashion Studio body-library transition. Its fresh repeat passed all 251 checks. The cause was not established. Pass 4B, production and headless anatomy also passed targeted final checks.
- **Unresolved Windows shutdown** · Source Pass 2 headless, Pass 7 headless and Pass 8 at 1440 × 900 returned `0xC0000005` after reporting zero assertion failures. Fresh repeats exited 0. An early headless preparation harness also hit the shutdown fault after a failed assertion. Its original gap-total comparison was replaced with the more direct repeated-pixel check because a fill can reclassify adjacent edges. Final preparation, local model and native close runs exited 0. The defect remains open. See [prior shutdown evidence](v17-anatomy-completion.md).
- **Extracted regressions** · At each desktop size, fitting passed 98 checks and alignment passed 18. Anatomy passed 65 at 980 × 685 and 66 at 1440 × 900 with the larger workload. Native close finished three renders, captured, played and saved both 2D and 3D frames and exited 0. Conversion reported zero failures. All 11 gallery formats passed. An isolated 1.8.0 profile seed passed seven checks and its 1.8.1 upgrade passed eight, including older drawing and movement recovery. The seed used the prior [reported EXE and PCK hashes](v18-fitting-completion.md).
- **Independent consumers** · Selective index cleanup passed. Transfer and atlas readers passed. The browser checks played the exported movements and verified website graphics. The independent Godot consumer read two timed movements with three and two pictures. Pillow compared seven prepared walk frames, the fitting exports with 14 sheets and the three-frame transparent APNG at 110, 110 and 175 ms at both sizes.
- **Provider evidence** · The regular online return used a simulated image and no submission. Provider/spending regression responses remained simulated. [Actual offline verification](offline-model-review.md) covered both installed developer models, regular desktop and network-disabled studio runs, one-picture editing, individual pieces, equipment preparation, saved repairs, previews, history, poses and exports. No paid credits were consumed. No generator was added to the ZIP or personal profile.

### Commands and evidence locations

Commands below show the local verification calls. Small local launchers in ignored `build/v181` expanded the README commands, captured their logs and supplied unique homes. The test sources and [direct Godot commands](../README.md#verify-preparation-and-repair) are in Git. The packaged launcher invoked the extracted `Pixel Art Studio.exe` with `--path` pointing to its own directory, `--resolution`, `--log-file` and an external `--script` from this repository, followed by `-- --testing-profile --artwork-home` and `--receipt`. No source project was substituted for the extracted PCK.

```powershell
git fetch origin main
python -B build/v181/regress.py full
python -B build/v181/regress.py repeats 'pass_2_head|pass_7_head|pass_6_1440|pass_8_1440|pass_4b_head'
python -B build/v181/regress.py finalchecks 'v17_anatomy_head|v2_character_production_head|pass_4b_head'
python -B tests/v15_index_cleanup.py
python -B tests/verify_artwork_package.py portable build/pass-9-f98aac6efc/bracken.pixelpack
python -B tests/verify_artwork_package.py atlas build/pass-9-f98aac6efc/atlas/atlas-manifest.json
node tests/pass_9_browser.mjs build/pass-9-f98aac6efc
node tests/v16_export_browser.mjs build/v181/full/v2_character_continuity_1440x900
# Independent consumer with a minimal project and tests/pass_9_godot.gd in the export folder
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path build/pass-9-f98aac6efc/godot --rendering-method gl_compatibility --script res://pass_9_godot.gd -- --testing-profile --artwork-home "$pwd/build/v181/consumer/home"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"
$desktop = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Pixel Art Studio 1.8.1 - Portable.zip'
Get-FileHash -LiteralPath $desktop -Algorithm SHA256
python -B build/v181/package.py exact extract "$desktop"
python -B build/v181/package.py exact verify
foreach ($size in @('980x685','1440x900')) {
    python -B build/v181/package.py exact retry v181_preparation $size "walk-$size"
    python -B tests/verify_animated_png.py "build/v181/exact/anatomy-$size/2D-animated.png" --durations 110 110 175
}
python -B tests/verify_prepared_walk.py build/v181/exact/walk-980x685 build/v181/exact/walk-1440x900
python -B tests/verify_equipment.py build/v181/exact/fit-980x685/aligned build/v181/exact/fit-1440x900/aligned
foreach ($id in @('sd15','sdxl')) {
    python -B build/v181/package.py exact retry v181_local 980x685 "local-$id" --model-store "$pwd/build/offline-ai-validation/store" --model $id
}
```

For the network-disabled checks the Windows harness verified the process token, used temporary per-container writable space and granted read/execute access to test files only. Matching binaries and the external test scripts were copied into the respective isolated test directories. The preparation run used a local copy of the harness pointing at its own directory and retaining logs. The studio model runs used the repository harness.

```powershell
$base="$pwd/build/v181/isolated-program"
python -B build/v181/offline.py walk181 "$base/Pixel Art Studio.exe" --headless --path "$base" --log-file "@OUTPUT@/receipt-walk181.log" --script "$base/v181_preparation.gd" -- --testing-profile --artwork-home "@OUTPUT@/home" --receipt "@OUTPUT@/test"
$base="$pwd/build/offline-ai-validation/verified-v181"
foreach ($id in @('sd15','sdxl')) {
    python -B tests/windows_offline_verification.py "v181-studio-$id" "$base/Pixel Art Studio.exe" --headless --max-fps 30 --path "$base" --log-file "@OUTPUT@/verification.log" --script "$base/v181_local.gd" -- --testing-profile --artwork-home "@OUTPUT@/home" --receipt "@OUTPUT@/results" --model-store "$pwd/build/offline-ai-validation/store" --model $id
}
```

## Limits, deviations and owner review

The six pages assist with placement and pixel selection. Complex crossed limbs, hair, clothing and equipment can share colors and require correction. An opaque picture needs isolation for automatic separation. No separate segmentation model was installed. The readiness check considers the current drawing, joints, layer order and pose. It cannot verify every directional drawing across the library, certify overlap during an entire performance or diagnose whether an absent part was intended. A movable drawing owns one drawn direction at a time. Additional directional artwork and custom anatomy use existing tools. Repairs on moving receiving layers require returning that layer to rest before painting.

The integration uses the existing drawing, library, Fashion, Equipment, Character Production and animation paths. Regression checks and the targeted scenario cover representative transfers. They do not establish every combination of older file, custom equipment and external workflow. The synthetic walking cycle demonstrates persistence and export. Hand cleanup, silhouette, ground contact, far-side artwork and natural movement still require human judgment. No human beginner panel or owner artwork evaluation was performed.

The [G7 decision](offline-model-review.md#additional-models-and-conditional-installation) leaves the two verified optional generators in place. No reviewed additional release established all requested capabilities together with acceptable commercial terms and practical local use. Clothed figure tests established limited visual evidence. Nonsexual nude figure generation was not tested. FLUX.2 klein 4B is the first candidate for a separately scoped trial, followed by Qwen-Image-Edit-2509 for reference work. Further exploratory installation outside the stated condition is pending owner direction.

**Stop for owner testing.** Try the original side-view drawing on a separate copy. Check direction, corrections at the elbow and hand, the belt and trouser repair after repeated movement, the hidden leg and arm, equipment fit, saved animation and closing the program. Decide whether the guide is approachable and the results meet the artistic standard before authorizing another pass.
