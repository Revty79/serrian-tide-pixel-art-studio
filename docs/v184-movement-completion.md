# Pixel Art Studio V1.8.4 · Movement and layer preparation

**Delivered for continued owner testing on December 13, 2026. Artistic acceptance remains open.** The rounded bend closed the measured holes and made a clear difference at the athlete’s elbow and knee. The front shoulder still shows a notch and a broken stripe. Deep bends still distort clothing. I would use these results as an editable first pass and review individual frames before shipping a game.

| Revision on main | Commit |
| --- | --- |
| Reviewed starting point, also the fetched remote tip before work | `8cec1cb06416ed1ea307a797e207bf9c608e54f4` |
| Application, release settings, detailed examples, viewer and guides | `e37ef446e545b8709148a6572935b8ef6ab5d99c` |
| Ending implementation and verification revision, including the 18-connection test | `99b371215d05ff7e912880a60cf106bf2b11d1da` |

The following report-only commit records delivery. Use `git log -1 --format=%H -- docs/v184-movement-completion.md` to identify it. Work stayed in the standalone Godot 4.5.2 application using Compatibility. The existing editable formats, fitting system, 3D renderer and animation engine remain in place. The [beginner walkthrough](character-preparation.md) covers the new controls.

## Where to start

Open `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.4 - Artwork review\index.html` locally. Keep the adjacent art folder with it. This separate review contains 146 files totaling 21,073,715 bytes. It uses no network services. Select **Playback**, pause, then step through the wave, left walk, run, sit, crouch, lantern and 3D run. Click the links below each clip for the animated PNG, transparent sheet pages and timing data. Editable character files and the wave and walk movements are included.

![Offline playback review](screenshots/v184-movement/playback.png)

Use **Pose comparison** to hold the improved pose on the right and change the left image. **Joint close-ups** includes 4× comparisons. **Layers** shows individual parts in their actual canvas positions. **Preparation** includes the original suggestions, checked pivots, selection review, far copies and movement test. **Sizes** shows each resting and equipped canvas. Switch between Fit view, actual size, 2× and 4×, with a light, dark or checked background. Scroll within an enlarged image to examine a joint. The player crops the actual exported sheets using their frame records. Use the decoder for timing checks.

## What went wrong and what changed

### Connections, saving and recovery

The exact sequence that produced the owner's earlier 18-joint drawing with zero attachments is unknown. The earlier file was unavailable for forensic comparison. A joints-only setup could be saved, replacing a skeleton could clear its connections, and the previous recovery path could miss accepted steps still inside the guide. A count of stored bindings also overstated readiness when a layer was empty or invisible. I found no evidence that a specific successful save converted 18 valid links to zero.

- **View → Joints → Layers → Test movement** is the main route. Name, file, layer, joint and visible attachment counts distinguish preparation from a usable test. Review lists the connections, unconnected pieces and possible omissions. A single connection allows a partial test. The program cannot decide which pieces a custom anatomy requires.
- A pending preview must be kept or rejected before moving on. **Reject preview** clears tentative work. **Rest** clears the test rotation. Undo and Redo change the draft. Cancel asks before discarding changes. **Keep & pose** commits the draft. **Keep & save…** also opens the thumbnail save flow. Accepted guide state can be checkpointed without a live selection or temporary bend.
- Zero visible connections block movement and pose capture. **Connect artwork** returns to setup. Saving such a draft requires an explicit decision. Replacing a skeleton warns about clearing connections. Before writing, serialization checks that the bindings will survive validation. When reading drops incompatible bindings, the original path is protected and a warning directs the artist to review and save a copy.
- The detailed scout retained 18 joints, 18 visible attachments, 12 overlap settings and two fittings through the actual guide buttons, position correction, navigation, Rest, Reject preview, Undo, Redo, Keep & pose, save and reload. One deliberately invalid link caused the next write to fail with the last good file byte-identical. The athlete used **Keep & save…** through the thumbnail picker for the front and **Keep & pose** plus a separate save for the profile. The front had 17 connected layers with hair in the head. The profile had 19 including two repairs. Both had 18 joints. A recovery checkpoint contained kept layers and excluded an unaccepted head move.

### Choosing and correcting the parts

The previous color/edge growth could run along similar skin or fabric past a joint. A nearest center cannot determine which surface is in front. The new [selection code](../src/part_selection.gd) grows from inset joint axes through connected ink, accumulating distance and color-change costs with additional costs outside each expected section. Neck, torso, distal hands and feet have distinct starting regions. The existing local reader supplies landmarks. Ear and shoulder positions inform the skull base, neck and scalp. Hair can be proposed separately or left with the head. A bald character has no missing-hair warning. The test also attached a separate bob to the scalp on a preserved bald base.

The reader supplied 18 suggestions on the front and none on this profile. Known projection coordinates were used to correct the dots and scripted artist selections refined the sleeves, hips and crossing arm. The scout uses authored boundaries. These are supervised examples. Clothing extraction uses reviewed brush or touching-color selections. It cannot reliably infer a strap from anatomy or restore the skin behind a shirt.

[Joint suggestions](screenshots/v184-movement/Front-dots.png) · [Four misplaced hip pixels](screenshots/v184-movement/profile-fragment.png) · [Opposite arm preview](screenshots/v184-movement/copy-shoulder.L.png) · [Compact movement test](screenshots/v184-movement/compact-test.png)

The brush has a visible radius, right-drag removal, cursor-centered zoom, pan, isolation and a held original comparison. The preview updates the affected selection during a stroke. **Correct this boundary** transfers pixels between two kept layers and protects existing overlap. **Separate clothing or a detail** can create an independent layer. The resting composite must survive the transfer. A deliberately misassigned shirt patch and a real four-pixel island at the hip exercised the review tool. It checks eight-way connected groups, uses edge contacts to suggest a destination, leaves uncertain groups for review and never erases an original. Review lists up to 256 groups per pass. Look closely at jewelry and individual fingers.

**Build parts** supports a blank part, existing drawing, reusable piece, independent variation, order, placement and confirmed replacement. **Duplicate to opposite side** previews one part or a complete arm or leg chain behind the body. Both shoes keep their direction. Each copied section has independent pixels and its own joint on the opposite side. Adjust placement and shade before accepting. An occupied target, missing joint or ambiguous multi-layer chain needs manual setup. Asymmetric markings painted into a limb will also be copied. Fitted equipment stays separate. Missing areas use optional repair layers or another drawing. The profile uses reviewed shirt and waist patches once for all poses. The front skips repair entirely.

### How the bend works

Independent rigid cuts pull apart. The previous flexible and smooth methods could pull neighboring fabric toward one child, pinch a joint or leave a wedge open. Merely enlarging their influence would risk more torso movement. I considered a weighted mesh, which would require reliable topology and influence assignments across arbitrary independent masks. This release uses a bounded inverse rotation of the existing raster pieces. No new mesh solver was built or benchmarked.

**Preview joint overlaps** measures several cross sections inside the limb. A narrower incoming section limits oversized wrists, elbows, ankles and knees. Earlier measurement from a wide shoe alone suggested a 47-pixel radius, corrected to 21 at this profile ankle. At an elbow or knee both prepared ends turn toward a shared angle, fading to the rigid transform within half the segment. The torso stays out of the shoulder and hip twist. A short strip sampled from the moving layer supplies a rounded extension only where the composite would be empty. The chosen layer, reach in pixels and flexibility are adjustable per measured joint. The other layers can stay rigid. Rest starts from unchanged pixels. The sharp option uses nearest pixels and the smooth option filters color with alpha.

**Keep joint overlaps** opts into the new mode. Existing rigid, flexible and smooth settings remain available. The [format notes](anatomy-formats.md) describe saved metadata. Automatic measurements target the standard named limb joints. Custom rigs retain manual setup. A width estimate can be wrong where pieces overlap. Large turns can expose missing material. Use the warning, compare layers and order, change the overlap or draw an alternate pose. Repeated posing always samples the preserved working art. Existing captured frames are independent.

## Visual findings

[Full front comparison](screenshots/v184-movement/paired-Front.png) · [Full profile comparison](screenshots/v184-movement/paired-Left.png) · [Scout at actual size](screenshots/v184-movement/Lantern-x1.png) · [Deep crouch at 2×](screenshots/v184-movement/Crouch-x2.png) · [3D run sample](screenshots/v184-movement/Run-3D-x1.png)

The originals are the repository's [Pass 2 scout painting](pass-2-completion.md) at 1024 × 1536, a developer-authored variation with overlapping sleeve, cuff, boot and coat ends, a deeper skin palette, original shoulder plate and lantern, and fresh clothed renders of the [bundled CC0 adult assets](anatomy-licenses.md). The two adult figures have different proportions, hair, complexions, clothing and hands. The scout tests folds, gold edging, hair highlights, fastenings, equipment and asymmetry. The athlete tests a crossing arm, fingers, outlines, shaded skin, shirt trim and long trouser stripes. Each scout size samples the full painting independently. Resting RGBA color counts rose from 772 to 2,682, 7,847, 20,349 and 34,019. These counts document retained detail only. Small hands and facial features simplify considerably at 64 × 128.

The comparisons hold the corrected 2D pose and source constant. The overlap-only variant adds covered material below visible layers, checking the same rest composite, then uses rigid movement. The separate scout demonstrates deliberately prepared layers together with rounded bends. The 3D character uses the same model as the athlete source and comparable joint turns in depth. Its projected hand and foot positions differ. The comparison uses the retained smooth mode in this build so the input layers and poses match exactly.

| Approach | Visual assessment at actual size and enlarged |
| --- | --- |
| Rigid | Keeps the plate and small details sharp. Independent cut ends show angular gaps and a hard crease at the knee. |
| Smooth joint bend | Reduces some rigid seams, but the inner elbow pinches, the wrist opens and the raised sleeve and lower leg separate in these poses. |
| Rounded overlaps | Best of the tested 2D choices for the athlete’s elbow, wrist and bent knee. The edges meet and retain recognizable shading. The upper sleeve has a notch, orange trim changes direction and the wrist has a small ledge. Filtering softens fine outlines. |
| Independently overlapping parts | Best foundation for the painted costume. The collar, belt and fitted plate remain separate. Rigid overlap by itself leaves angular knees and can repeat or smear the hidden texture. The scout’s raised upper sleeve still narrows, and the lantern follows the wrist without a changing finger grip. |
| Existing clothed 3D | Best profile silhouette and depth for the lifted limb. It can show new surfaces. The front shirt pulls open near the neck, and the arm and boots have a different projected shape. The run repeats poses. Lighting and texture sampling differ from painted pixels. It is much slower here. |

The wave reads as a lift, independent hand turn and return. The walk and run expose sliding feet, a small strip of borrowed shirt trim, stiff torso motion and repeated far-side details. The tight crouch kinks the trouser stripe. The seated hip has a stepped edge. The test harness places finished sit and crouch pictures against a common floor. There is no automatic foot planting, seat contact, cloth physics or reconstruction of a hidden surface. The scout head turn is in-plane. Review the complete cycles, especially the join between last and first pictures.

### Matched 4× crops

The left half shows smooth joint bending and the right half shows rounded overlaps. Each half comes from a 124 × 124 area at the same pivot.

![Raised shoulder and sleeve](screenshots/v184-movement/Front-shoulder.L.png)
![Bent elbow](screenshots/v184-movement/Front-elbow.L.png)
![Wrist and thumb](screenshots/v184-movement/Front-hand.L.png)
![Bent knee](screenshots/v184-movement/Front-knee.L.png)
![Profile knee and stripe](screenshots/v184-movement/Left-knee.L.png)

## Technical observations

Windows 11 Home, Ryzen 5 5600G, 31.4 GiB visible RAM, Radeon RX 6600, Godot 4.5.2 stable, OpenGL Compatibility. These are single-run observations under development load. They include no integrated-GPU test or new capacity claim. The guide still limits work to 1,048,576 total pixels and 32 layers. The general drawing limit stays at 4,096 per side. Existing animation and export safeguards remain active.

### Size and rendering cost

The table uses the extracted application at 1440 × 900. Partition measures the flat suggestion. Setup includes that partition, application and the composite equality check. Pose includes the layered draw, two fittings and compositing. Layer bytes describe allocated cropped body pixels only. Overlap counts include covered material in the authored scout.

| Canvas | Partition ms | Setup ms | Pose ms | Layer bytes | Added overlap pixels |
| --- | ---: | ---: | ---: | ---: | ---: |
| 64 × 128 | 2.55 | 4.71 | 4.73 | 5,780 | 135 |
| 128 × 256 | 10.54 | 19.28 | 8.28 | 23,216 | 471 |
| 256 × 512 | 25.69 | 43.95 | 9.79 | 95,652 | 1,950 |
| 512 × 1024 | 100.87 | 185.47 | 30.99 | 382,156 | 8,008 |
| 1024 × 1024 | 208.92 | 353.43 | 62.03 | 863,684 | 17,904 |

For the 192-square athlete, partition took 6.45 ms, setup through coverage took 12.82 ms and ten crisp poses took 12.58 ms total. The final sprite had no colors outside its source palette. The 1024-square athlete partition took 236 ms front and 167 ms profile. Smooth versus rounded pose plus composite took 52.50 versus 65.29 ms front and 40.47 versus 61.98 ms profile. Filtered pose including PNG writing took 160 and 178 ms. The 3D raised and stepping renders took 1,120 and 1,160 ms. The larger canvas can be slow during interactive adjustment. The 980 × 685 window gave 64.09 and 60.86 ms for those rounded poses and 62.55 ms for the largest equipped scout.

Source Godot reported static peaks of 398,445,999 bytes for movement and 371,451,039 bytes for the detailed art run. The release executable reports zero for this counter, so total packaged process and GPU memory remain unmeasured. Neither the source peaks nor the layer byte counts describe whole-machine requirements.

### Pixel measurements and corrections

At each moving pivot the test counted fully clear pixels inside 90% of its proposed radius. Front counts for shoulder, elbow, wrist, hip, knee and ankle were 84, 66, 22, 135, 175 and 47 with smooth bending and zero each with rounded overlaps. Profile counts were 0, 0, 0, 128 and 28 for shoulder, elbow, hip, knee and ankle and zero each afterward. The selected radii are also used by the new method. This is a targeted hole test. A broken outline outside the circle, an overfilled joint or a wrong color can still pass.

An independent Pillow decoder checked all 96 frames at each desktop size. It verified RGBA bytes against each sheet cell, transparency, frame dimensions, loop setting and duration. Counts below give total frames and distinct pictures. Repeated holds and return paths contribute to the totals.

| Wave | Walk | Run | Sit | Crouch | Lantern | 3D run |
| --- | --- | --- | --- | --- | --- | --- |
| 17 / 12 | 15 / 15 | 12 / 12 | 12 / 7 | 12 / 7 | 16 / 16 | 12 / 7 |

The wave uses nine captures and eight intermediate frames. The walk uses eight captures and seven intermediates. Both were saved and reopened. The opposite arm remained byte-identical in the sampled wave area. Changing preparation left the captured pictures and source intact.

The first independent scan found moving three- and four-pixel specks in profile actions. The hand included four hip pixels at rest. **Check for detached pixels** proposed **Move to Hips** before copying the far side. The scout’s cuffs and coat hem also exposed misassigned groups at different sizes. I adjusted the authored source boundaries and tested again without erasing pixels or cleaning finished exports. The final seven cycles, both improved athlete poses and all five scout rest/pose pairs each had a single eight-connected silhouette at alpha ≥ 128. The old smooth profile pose still had a separated area. These expectations apply to these examples only. Detached ornaments can be intentional.

## Verification record

Every run used a fresh isolated test profile except intentional seed/restart and upgrade pairs sharing their own synthetic home. The desktop scripts exercised the actual scene and windows using controls and direct methods. They do not replace independent human usability evaluation. I used no owner files, personal model installation, provider credentials or paid credits. No online generation was attempted.

- Ran the [README verification commands](../README.md#verify-the-studio) in a final batch with 18 headless and 22 windowed runs, 4,246 checks and zero failed assertions. This includes passes 1–10 and 4B, picture conversion, learning, animation, game sprites, character production and continuity, and Anatomy. The harness used the non-console sibling of the same engine, captured standard output and supplied isolated artwork, receipt, output and reference paths. An earlier batch run during edits with script errors was excluded and repeated from stable sources.
- Built with `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"`. Compared the staged scripts, scene, export and project settings with the working tree, 111 files matching. Extracted the exact archive, checked every CRC and compared all 3,177 extracted files byte for byte with the Desktop ZIP. The executable and PCK in all three isolated offline runs also matched.
- Ran [detailed movement commands](../README.md#verify-detailed-character-movement) with both window sizes using the extracted executable, its directory as the working directory and absolute paths to the external tests. The packaged pose reader supplied the local detector. `v184_movement` passed 93 checks, `v184_art` passed 41 and `v184_connected` passed 16 at each size. Ran the independent decoder on both sets. The local Chrome review test exercised playback, stepping across the wrap, seven actions, all layer and preparation choices, five sizes and zoom. Inspected samples at actual size and 2× and joint pairs at 4×.
- Also ran `v17_anatomy` (65 compact, 66 large), `v18_alignment` (18 each), `v18_fitting` (98 each), `v181_preparation` (82 each), `v182_files` (58 plus 5 after restart each), `v182_save_as` (27 each) and `v183_progress` (31 each) on the extracted application. The gallery check recognized 11 formats. The conversion check reported zero failures. The 1.8.3 seed and 1.8.4 synthetic upgrade passed 7 and 8 checks. Normal native close after capturing, playing and saving two 3D and two 2D frames exited cleanly.
- The first file browser run expected Save As immediately for an intentionally unattached drawing. Its thumbnail assertion and dependent restart failed. The updated test explicitly checks the new draft warning, confirms it and retains the original save and restart checks. The first scout fixture incorrectly selected torso fitting for the plate. Pinning the plate to the shoulder corrected that setup.
- Ran `python -B tests/v15_index_cleanup.py`, `python -B tests/v181_model_probe.py`, `tests/verify_artwork_package.py` for portable and atlas outputs, `node tests/pass_9_browser.mjs`, `node tests/v16_export_browser.mjs` and the separate `pass_9_godot.gd` consumer. The local checks passed. `verify_prepared_walk.py` matched seven pictures and an empty cell at each size. `verify_equipment.py` matched seven pictures across 14 sheets per run. `verify_animated_png.py` matched 110, 110 and 175 ms and transparency at both sizes.
- Online provider responses in regression tests were simulated. Genuine local runs used `python -B tests/windows_offline_verification.py` with zero network capabilities and preverified developer stores. The source `v181_local.gd` part and repair tests passed 16 checks per model on Vulkan. Packaged `v183_local_progress.gd` completed two SD 1.5 jobs (14.475 and 9.601 s) and two SDXL jobs (61.959 and 46.067 s). CPU cancellation reported 6 ms with no partial result or spending entry.

For an extracted-package run, start in the project folder, set `$app` to the fresh extraction directory and use the following pattern. This shows the actual launch switches for the connected test. `$b` points to the corresponding layered test receipt. The harness gave each command its own log.

```powershell
$test = "$pwd/tests/v184_connected.gd"
$out = "$pwd/build/connected-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $out | Out-Null
Push-Location -LiteralPath $app
try {
    & "$app/Pixel Art Studio.exe" --path $app --log-file "$out/application.log" --resolution 980x685 --script $test -- --testing-profile --artwork-home "$out/home" --receipt $out --prepared $b | Out-File "$out/stdout.txt"
    $LASTEXITCODE
} finally {
    Pop-Location
}
```

### Windows exit defect remains open

The final README batch recorded one Windows access violation, `0xC0000005`, after Pass 9 at 1440 × 900 reported all 141 checks passed. A fresh rerun exited normally. An earlier integrated batch also saw it after headless 4B, desktop Pass 3, learning and continuity. The extracted compact preparation and some compact movement runs also faulted after their passing totals. Repeats including the final 93-check compact run exited zero. The unsuccessful browser attempts also faulted on exit. The engine trace reported signal 11 without usable native symbols. Occurrence in a headless process weakens an explanation confined to window interaction. The evidence does not identify a root cause or establish a fix. A successful ordinary close and successful repeats cannot rule out recurrence.

## Delivery and remaining review

- Windows ZIP at `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.4 - Portable.zip`
- Size **176,243,594 bytes**
- SHA-256 `079067C1A493E0AE578C3398B97CA38B02E685B21A0639AC3BC58EFA0D88E7CD`
- EXE SHA-256 `6550D21B8B7BD8777549651E4F9142E2D85510BD46305CAA840AF84C7B937FA2`
- PCK SHA-256 `C5C3B74179059D5FD2C67BAAB3176174E0304457057DBDFAA1237FD671D70650`

Extract the complete folder and follow the [Windows guide](windows-install-and-update.md). The independent artwork review is outside the application ZIP. The repository includes the fixture sources, tests, viewer builder and selected screenshots. The production-art requirements are permanent in [AGENTS.md](../AGENTS.md).

The owner's exact picture and earlier failure file were unavailable. The supplied examples test the requested actions across the set. The five canvas sizes use the scout and the matched five-method comparisons use the athlete at 1024 square. The 3D run is the existing 512-square template. A full cross-product of every character, pose, method and size was not run. The local reader still needs manual help in profile. No new AI model, engine integration, reconstruction, 3D modeling or cinematic workflow was added.

Owner review remains necessary for shoulder and wrist shape, believable weight and foot contact, clothing continuity, the look of the hidden side, and the ease of preparing a real character. Try a copy of the original 1024-square character, confirm the saved attachment count after reopening and compare the complete wave and walk. This pass stops here.
