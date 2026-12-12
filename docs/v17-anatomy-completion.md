# Pixel Art Studio 1.7.0 verification report

The work started at `614f50db7aad7284dc39980c977c4d26ef3da802`. The application implementation is `da2b828af3e39157d3b845bf74105dd0838079dd`. The packaging revision `db104d5d5eba3d4cfd0854fdac2cf1eef4c0dee8` excludes Python caches. This report and its captures are a later documentation commit.

## Delivery by stage

| Stage | Implemented and exercised | Remaining qualification |
| --- | --- | --- |
| A1 | Welcome and More studios open the same 3D workspace. Two adult foundations share the licensed 26,756-triangle MakeHuman body and 163-bone rig. Camera orbit, pan, zoom, preset views, projection, alignment and resetting use Godot's Compatibility renderer. | Independent anatomical accuracy review and integrated-graphics performance are open. |
| A2 | Morphs update the figure and joint positions together. Separate limbs, build, muscle, height, torso, face, skin, hair, eyes and surface controls are editable. Projects and appearance presets reopen locally. Undo, redo, resetting, locked randomization, and duplication are available. | Expert review of extreme morph combinations and garment fit is open. Artist-authored facial hair styles are absent. |
| A3 | Manual rotations, joint selection, finger joints, bounded angles, undo, mirror, and reusable starter and saved poses. Pose search, collections, favorites, duplication and explicit deletion share one library. | The 3D workspace uses angle controls for body-part edits. Library preview opens the actual character pose. Per-entry thumbnails are absent. |
| A4 | The packaged MediaPipe CPU reader performed real detection and retargeting from a licensed JPEG. The screen shows confidence and lets the user mark or correct joints. Detection starts only after a local picture is chosen and no provider request is made. | Single-view estimates leave depth, rotation and occlusion ambiguous. Multi-person rejection, no-person messaging and manual marking are available, with broad reference-quality assessment open. |
| A5 | Transparent 3D renders at multiple viewing angles and output sizes feed the existing pixel converter and editor. Palette reduction, stepped shading, outline, separate rendering detail and canvas size, and actual-pixel viewing are available. | Rendered lighting includes bands and directional shading. Cast shadows and independent material layers are absent. Artistic acceptance is open. |
| A6 | Shipped clothing and hair meshes follow the weighted body. The accessory set includes asymmetric hand and wrist attachments, plus basic shoes, headwear, protective gear, belt and jewelry. A rendered body can continue as a separate Fashion Studio source. | The first pass uses starter clothing and rigid accessory shapes. User-authored 3D garment fitting, deformation of loose clothing, interchange of layered renders, and equivalent clipping quality across extreme fits remain open. |
| A7 | A 3D movement plan stores editable key poses, view count, timing and loop settings. The package feeds captured and generated pictures to existing Animation Studio and Character Production, including editable frames, sheets and animated PNG. Eight directions were exercised with a single character. | Templates provide starting poses. Realism of gait, foot contact and final motion needs owner review. |
| A8 | Separate saved formats, Artwork Library handling, automatic recovery integration, context help and two Academy exercises. The 3D view offers a lighter preview, threaded finishing for image renders, and bounded batch capacity. Adult study requires a session acknowledgement of age 18+. | A guardian-managed lock and independent first-time-user tests are open. This pass does not establish a supported integrated-graphics hardware floor. |
| A9 | Layered and flat artwork keep separate original and working pixels. Editable joints, exact layer-name suggestions, manual separation, parent-child motion, hand and foot following, flexible bending, source comparison, missing-area highlighting, shared reference support, and original practice artwork. **Capture Pose as Frame** works from both modes. | In-between generation from captured poses uses the current session. The saved animation carries the captured pixels and timing. Independent review of bend quality across more subjects and large layered rigs remains open. |

The report records a working implementation and bounds on the evidence. Complete acceptance of the broader V1.7.0 assignment remains open.

## Architecture, storage and rights

- The studio continues to use Godot 4.5.2, GDScript, native skeleton skinning and the OpenGL Compatibility renderer. The compiler preserves MakeHuman topology, joint sample positions, weights, cloth fitting maps and selected sculpt targets. Character changes resample the asset's authored points instead of scaling a thumbnail.
- 2D layers use connected transforms and, where selected, a joint-weighted triangle warp. Each redraw samples the preserved working pixels. The pixel-preserving sampler keeps original colors. The smoother sampler filters premultiplied alpha. Areas cleared by reposing are highlighted for inspection, with their actual contents left to the artist.
- New saves preserve the original source and the assigned parts separately. Frame captures use the same editable animation format and export path as existing movements. One-pose edits and re-rendered movements produce independent pixels. [Format descriptions](anatomy-formats.md)
- MakeHuman supplies the CC0 adult mesh, weights, rig, morphs and selected system meshes and textures. The optional local CPU reader uses Python 3.12.10, Apache-licensed MediaPipe 0.10.32 and Pose Landmarker Lite. The separate runtime and weights are excluded from Git and artwork packages. [Asset-level provenance and redistribution terms](anatomy-licenses.md)

## Verification

The developer suites used isolated profiles, original practice or synthetic artwork, and a CC0 reference. No personal artwork or API credits were used. The legacy provider regressions used synthetic responses where their existing fixtures do so.

- The 17 original headless suites reported zero check failures. This includes the V1.6 continuity suite with 113 checks. The visible V1.6 suite reported 121 checks at each of 1440 × 900 and 980 × 685. The original visible suites listed in the README also ran. A late thumbnail result accessed a removed button during the initial Pass 8 run. The final build bounds the asynchronous result before updating its button.
- The new headless suite passed 17 checks. It covers the pinned mesh and rig, round-trip versioned files, malformed connections, source preservation, independent joints, original 2D colors, alpha, and an actual triangle bend with different rigid and filtered results.
- The exact extracted application performed **Pose → Capture → Pose → Capture → Play → Export** at both sizes for both 3D and 2D. It kept the first frame's pixels after the pose changed, added an in-between, duplicated and reordered captures, changed timing, saved and reopened the animation, and edited real pixels in Draw Artwork. Pillow independently decoded both transparent sheets and three-picture looping APNGs at each size, with authored timing of 110, 110, and 175 ms. The 2D sheet is 300 × 124 and the 3D sheet is 384 × 256.
- Eight walk directions yielded 48 editable pictures and reopened in the standard animation file. The run exercised front, side and back views, a 512 × 1024 picture, and at 1440 × 900 a 4096 × 4096 render containing visible subject pixels and a transparent corner.
- The upgrade trial seeded a fresh profile through the extracted 1.6.0 program. The extracted 1.7.0 program opened the drawing, two movements and approved artwork, and retained the synthetic protected credential, allowance, usage, prompts, recent files, and Creation History. The two sides reported seven and eight checks respectively, with zero failures.
- The long scripted desktop suite completed 66 checks at 1440 × 900 and 65 at 980 × 685, with zero check failures, then exited with Windows access violation `0xC0000005` during shutdown. The same issue occurred in a shorter render segment of that harness and persisted when using the ordinary launch scene or omitting screenshots. A separate ordinary-window test opened the installed workspace, adjusted and rendered the figure, captured and played two poses in each mode, saved the work, and closed with exit code zero. Godot reported resource warnings during shutdown. This evidence establishes the ordinary close case exercised and leaves the extended shutdown failure open.
- A staged editor import exited with a Windows fault on one build attempt. A fresh build succeeded. The packaging audit caught generated Python caches in an intermediate ZIP, so the final archive is built with an explicit cache exclusion.
- The source tests and extracted tests used normal connected Windows networking. The pose reader worked locally with its shipped runtime. A network-disconnected environment was unavailable for independent verification in this session. No network-isolation result is claimed.

## Performance observations

The Windows workstation used a Ryzen 5 5600G and Radeon RX 6600 with Godot reporting the Compatibility renderer on the RX 6600. These timings are elapsed desktop measurements from the exact portable binary. They vary with warm-up, system activity, picture size, palette and detail settings.

| Operation | 1440 × 900 walkthrough | 980 × 685 walkthrough |
| --- | ---: | ---: |
| Three finished 128 × 256 views | 0.775 s | 0.728 s |
| CPU reference estimate including helper launch | 1.961 s | 1.973 s |
| Eight walk views, 48 pictures at 64 × 128 | 1.907 s | 1.926 s |
| One 512 × 1024 render with unrestricted palette and outline off | 0.035 s | 0.022 s |
| One 4096 × 4096 render with unrestricted palette and outline off | 0.133 s | Not run |

The source suite reported a Godot tracked allocation peak of approximately 294 MiB when rendering the 4096-square picture. The compact source walkthrough without that picture reported approximately 204 MiB. The release executable did not supply the Godot tracked-allocation counter, so these are source-build figures.

## Screenshots from the extracted executable

| View | 1440 × 900 | 980 × 685 |
| --- | --- | --- |
| 3D workspace | [Anatomy preview](screenshots/v17-anatomy/1440x900-01-anatomy.png) | [Anatomy preview](screenshots/v17-anatomy/980x685-01-anatomy.png) |
| 3D Pose → Capture → Play | [3D frames](screenshots/v17-anatomy/1440x900-03-3d-capture.png) | [3D frames](screenshots/v17-anatomy/980x685-03-3d-capture.png) |
| Layered courier with joint guides | [Movable drawing](screenshots/v17-anatomy/1440x900-04-movable-drawing.png) | [Movable drawing](screenshots/v17-anatomy/980x685-04-movable-drawing.png) |
| 2D Pose → Capture → Play | [2D frames](screenshots/v17-anatomy/1440x900-03-2d-capture.png) | [2D frames](screenshots/v17-anatomy/980x685-03-2d-capture.png) |
| Directional walk in Animation Studio | [Eight-view project](screenshots/v17-anatomy/1440x900-05-directional-walk.png) | [Eight-view project](screenshots/v17-anatomy/980x685-05-directional-walk.png) |

## Reproduce

Run the existing verification commands in the README. The new artifact and desktop commands below require isolated output and artwork folders. Use a separate licensed single-person photograph for the local detection test.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v17_anatomy.gd -- --testing-profile --receipt "$pwd\build\anatomy-format-check"
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v17_anatomy.gd -- --testing-profile --artwork-home "$pwd\build\anatomy-source-profile" --receipt "$pwd\build\anatomy-source-evidence" --pose-runtime "$pwd\build\anatomy\Pose recognition" --reference "<licensed JPG>" --large
python -B tools/build_pose_runtime.py build/anatomy "build/anatomy/Pose recognition"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"
```

In the extracted package, use **Pixel Art Studio.exe** with `--path <extracted directory>`, the absolute script path, separate artwork and receipt folders, and either desktop resolution. The packaged runtime is found next to the EXE. Use `tests/v17_native_close.gd` with `--render` for an ordinary close through the launch scene. Use `tests/v16_profile_upgrade.gd` with `--seed-existing` on the 1.6.0 executable, then rerun without it against the same isolated profile in 1.7.0.

## Desktop archive

| Item | Verified value |
| --- | --- |
| Desktop file | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.7.0 - Portable.zip` |
| Bytes | 176031620 |
| SHA-256 | `7B8020C4285CC3D4C35E2A88F776739CA65497EAF790A818EF7F2A48101E349D` |
| Windows executable file version | 1.7.0.0 x64 |
| EXE SHA-256 | `3BCEDF91B14B55EFDA1E7320C29A4C454F5ED4821819A37D801B62E3B20D894D` |
| PCK SHA-256 | `DF926540A86D81E33A1E7F0588A24D1E1B0BD2EF60BF56E3BBBB7624608D58C2` |

The final ZIP passed CRC verification for all 3,177 members. Its non-cache contents match the desktop-tested package and its executable and PCK hashes match exactly. The Desktop copy was hashed and extracted into a fresh isolated test folder. That extraction repeated the 3D render and both capture and save workflows, and the ordinary close returned exit code zero. The program and its pose reader can be moved together to another Windows x64 installation. Artwork, libraries, saved credentials, and preferences continue to live in the user's separate artwork profile.
