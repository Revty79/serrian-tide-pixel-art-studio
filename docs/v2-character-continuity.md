# Pixel Art Studio 1.6.0 delivery and verification

## What changed

- Character Production can start with a layered drawing, saved artwork, an imported picture, or an empty project. A single editable project keeps the name, size, placement guides, reusable artistic preferences, and approved views before any movement is added.
- Choose a view independently of the timeline. Finish and explicitly approve its reference, open an editable copy, or replace or remove the reference. An existing movement keeps its own editable pictures. A linked drawing opens as a protected copy with layers when its pixels still match the approved snapshot. An embedded snapshot can be opened as a single-layer copy when the editable source is unavailable or has changed.
- A missing direction can reuse an existing movement's starting idea, original requested timing, ordered stages, and camera and playback choices. It starts with the approved matching reference when available. The project can also start from the primary artwork.
- Finishing remembers preparation and separates visible standing size, drawing space, and intended game display size. A movement uses one shared fit. The edge and whole-picture cleanup options report how much sampled artwork became transparent. The original remains available in Creation History.
- The request editor keeps a named local template library and can open the full submitted instructions. A change to the direction, reference, provider, generation settings, or prompt settings requires another review of a manually edited request. Still and GIF size and quality choices are independent within the session.
- The regular source launcher and portable build use the same default personal profile. The test launcher uses a separate home. **File → Artwork and app folders** opens the three relevant folders in Explorer.
- Timeline thumbnails keep their artwork as the preview size changes. Artwork Library excludes disabled frames from exports by default and keeps each movement's authored playback. Deliberate inclusion and playback overrides are available.

## Integrated check on Windows

The fixture was an original synthetic courier drawn for these tests. It has a 256 × 512 canvas, front and left silhouettes 160 and 82 pixels wide, 420-pixel standing height, ground row 460, and origin (128, 460). The right wristband is visible from the front and hidden from the left. Its two GIFs contain eight pictures each. Additional synthetic PNGs exercise near-white gradients, partially transparent halo edges, existing clear areas, isolated dots, protected highlights, and varying backgrounds. [Fixture source and artwork](../tests/fixtures/v16/)

| Workflow | Observed verification |
| --- | --- |
| A · Setup | The desktop test opened a layered drawing, created a project with four views, and saved and reopened the primary reference with zero visible movements. |
| B · Approved views | The test selected Left before animating, compared the exact still payload with the reviewed text, finished the returned side view at the inherited height, saved a separate editable reference, and reopened both approved snapshots. |
| C · Related movement | The test captured the exact front walk payload and sent a second simulated request from the missing Left cell. The Left request inherited eight pictures at 130 ms, the ordered stages and camera choice, and the approved side picture. Both walks stayed independent. |
| D · Timeline | Small, medium, and large previews retained real images. Single and grouped drag handlers kept frame identities. Disabled pictures stayed editable. The test exercised inspect all, re-enable, layer editing of one picture, timing, Undo, Redo, and reopening. |
| E · Workspace updates | Accepting, duplicating, renaming, and removing movements refreshed the production view. Removing a reference left both movements and the primary snapshot intact. |
| F · Request isolation | Direction changes triggered another review of edited instructions. Switching back to a still request cleared the animation override. The Turning starter resolved both view names. A locally archived result reopened with the exact submitted instructions and no new provider call. Existing provider contract suites exercised the other connectors. |
| G · Exports | Godot imported seven frames with the 175 ms first frame, shared origin, and authored play count. An independent PNG decoder verified all seven distinct transparent website APNG frames, their durations, and three plays against the individual PNGs. Chrome and Phaser loaded the atlas and played seven frames three times. The Atlas-ready manifest passed the independent file check. Opting in exported eight pictures and marked the disabled one in the companion. |
| H · Continuity | The published 1.5.0 portable seeded a fresh test profile. The extracted 1.6.0 release read its protected synthetic credential, allowance, usage, guidance, recents, local custom prompt, Creation History, and editable files. The production walkthrough also checked the new metadata after reopening and confirmed the original layered file was byte-identical. |
| I · Cleanup | Controlled fixtures verified narrow tolerance, existing alpha, protected light eye color, isolated dots, crop geometry and sampled cleanup feedback across changing backgrounds. Previous game-sprite regressions also exercise protected areas, global cleanup, and multiple halo widths. |

### Rendered package captures

- [1440 × 900 Character Production with both walks](screenshots/v16/1440-character-production.jpg)
- [980 × 685 full request instructions](screenshots/v16/980-full-request.jpg)
- [980 × 685 directional reference finishing](screenshots/v16/980-directional-finishing.jpg)
- [980 × 685 timeline with real large thumbnails and a disabled picture](screenshots/v16/980-timeline.jpg)

## Commands and results

The existing README Godot commands were run with 4.5.2 stable. The table shows successful runs. Each case used isolated data.

| Suites | Checks | Failures |
| --- | ---: | ---: |
| Passes 1, 2, 3, 4, and 4B | 103, 114, 65, 92, 13 | 0 |
| Passes 5, 6, 7, 8, 9, and 10 | 101, 216, 87, 193, 117, 37 | 0 |
| Picture conversion, learning and sprites, animation workflows, game sprites, and 1.5 character production | 57, 67, 72, 78, 78 | 0 |
| 1.6 source continuity | 113 | 0 |
| Extracted 1.6.0 at 1440 × 900 | 121 | 0 |
| Extracted 1.6.0 at 980 × 685 | 121 | 0 |
| Real portable upgrade, 1.5.0 seed and 1.6.0 reopen | 7 + 8 | 0 |
| Extracted package main-scene conversion smoke | 16 | 0 |

The old Godot suites contributed 1,490 successful checks altogether. Pass 2 initially reached 114 successful assertions and then exited with a native crash during headless shutdown. A rendered 980 × 685 run completed the same 114 checks and exited successfully. Godot also reported resource, object, and texture allocations at shutdown in multiple automation runs, including the historical 1.5.0 executable. These messages are recorded as engine shutdown issues. The first supplemental conversion smoke used the wrong-size fixture for its fixed 793 × 426 assertions. The recorded main-scene result used the established fixture. A packaging attempt also hit a native Godot crash after writing the PCK. The normal build command succeeded on retry, and the final archive comes from that successful run.

The desktop runs used the Compatibility renderer on the AMD Radeon RX 6600 and produced the captures above. The desktop walkthrough took 8.21 seconds at 1440 × 900 and 8.19 seconds at 980 × 685. The source walkthrough completed in 8.32 seconds with a 120.1 MiB Godot debug allocation peak. The stock release template reported zero for that debug counter. The 24-movement sample stored 192 pictures and 80,413 bytes of deduplicated compressed art in a 141,114-byte file. The measured save-and-reopen scenario took 29 ms in the final desktop runs. This sample deliberately shared artwork. Independently stored full-resolution layered pictures will need separate capacity measurements.

Repeat commands using the repository paths and generated isolated receipt folders.

```powershell
& '..toolsGodot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_character_continuity.gd --quit-after 7600
& '..toolsGodot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_2.gd --quit-after 6200
python -B tests/v15_index_cleanup.py
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1
& $extractedExe --path $extractedFolder --resolution 1440x900 --log-file $normalLog --script $continuityScript --quit-after 6500 -- --receipt $normalReceipt --fixtures $fixtureDirectory
& $extractedExe --path $extractedFolder --resolution 980x685 --log-file $compactLog --script $continuityScript --quit-after 6500 -- --receipt $compactReceipt --fixtures $fixtureDirectory
& $previousExe --headless --path $previousFolder --script $upgradeScript -- --artwork-home $upgradeProfile --picture $syntheticPicture --version 1.5.0
& $extractedExe --headless --path $extractedFolder --script $upgradeScript -- --artwork-home $upgradeProfile --testing-profile --picture $syntheticPicture --version 1.6.0
& $extractedExe --path $extractedFolder --resolution 980x685 --script $mainSceneSmoke -- --artwork-home $conversionProfile --testing-profile --picture $conversionFixture
node tests/v16_export_browser.mjs $normalReceipt
python -B tests/verify_animated_png.py $websitePng --plays 3 --durations 175 130 130 130 130 130 130 --stills @framePngs
python -B tests/verify_artwork_package.py atlas $atlasManifest
```

## Decisions and open validation

- The existing animation format uses one pristine internal slot while a character has zero movements. The production list and exports omit it. The first real movement replaces it and existing projects retain their earlier behavior.
- The 24-movement, 120-pictures-per-movement, 720-picture, 128 MiB compressed-art, and 96 MiB undo limits remain. A future capacity change needs measurements of independently stored layered frames, preview cache pressure, save and reopen, undo, and multipage exports. The character's artwork proportions and movement choices remain configurable.
- Godot's SpriteFrames supports a loop switch. The Godot helper returns a finite play count in companion metadata for the game to apply. The APNG and Phaser outputs applied finite playback directly in the verification.
- A provider may still alter identity, style, or anatomy, and local cleanup can require manual work where the foreground and background share colors. The two AI workflows used simulated responses with synthetic artwork and incurred no charges. There was no new live provider or offline model verification in this refinement.
- The tests exercised real rendered controls through scripted selections, dialogs and workflows. Independent first-time-user, screen-reader and alternate Windows hardware checks remain open. All verification profiles were isolated, and the owner's three artwork files and regular profile were outside the tests.

## Desktop archive

| Detail | Value |
| --- | --- |
| Desktop file | `C:UsersirevOneDriveDesktopPixel Art Studio 1.6.0 - Portable.zip` |
| Version | 1.6.0.0 Windows x64 |
| Bytes | 35960537 |
| SHA-256 | `2DB81E025481FECBBC32150C14442D99DD9676C20545CF9CAF8113A3816023FA` |
| Build source | `891b16170de0967bb0b398cacb48b1d3db5dd516` |

The Desktop archive matched the build hash and was the file used for extraction. The extracted archive contains `Pixel Art Studio.exe`, `Pixel Art Studio.pck`, `Start here.md`, `Godot-LICENSE.txt`, and `Godot-NOTICES.txt`. The staging check compared 99 tracked package inputs with the source checkout. Test profiles, personal artwork, credentials, creation history, and model files are outside the package.
