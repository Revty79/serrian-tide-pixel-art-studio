# Pixel Art Studio 1.8.2 · Saving and opening files

December 12, 2026 · Windows x64 · Ready for owner testing

## What the fix changes

In an isolated 1.8.1 session, I saved a movable character, changed its elbow angle to 48 degrees and chose **File → Save As**. No picker appeared and the original file acquired the new pose. Reloading preferences lost the shortcut to the movable character. These were two reproducible problems. I did not inspect or try to recover the owner's drawing files during this fix.

In 1.8.2 the character and its captured movement have separate save commands. Save As asks for a file and the original kept its checksum in the test. A saved movement opened from Anatomy retains the timeline. The separate command to make a drawing movable can still use an animation frame.

**Ctrl+O** opens the full browser from every studio. First save, **Save As**, imports, reference choices, exports, folders, backups, workflow files and optional local model package choices share its thumbnail grid, search, locations and preview. Context-specific actions still filter the types they can use. **By filename…** keeps the user in the same window. **Save** on an already named document still updates that document. **Ctrl+Shift+S** chooses a name and folder. See the [picture guide](equipment-and-gallery.md#save-by-picture).

| Save | Open |
| --- | --- |
| ![Save in the extracted app](screenshots/v182-files/save.png) | ![Open in the extracted app](screenshots/v182-files/open.png) |
| **Existing file** | **Folder choice** |
| ![Keep both and explicit replacement](screenshots/v182-files/keep-both.png) | ![Check the destination by picture](screenshots/v182-files/folder.png) |

The name field adds the expected ending and shows the destination. Matching names offer **Keep both**, which suggests a numbered copy. Replacement requires a separate action where the workflow allows it. Imported pictures and protected sources retain their existing checks. A changed file size or modification time invalidates the replacement prompt. This check cannot detect a concurrent edit with the same size and timestamp. The studio refuses a new sheet name if its timing file already exists.

Welcome uses actual filenames and small previews for supported recent items. Open saved work remembers the last artwork folder. Gallery shortcuts, library records and original files remain separate. Save As starts with the current file when available. For a new file the browser can remember the folder used for that type. **Show in folder** locates a file from a virtual list.

## Verification

- Built with Godot 4.5.2 and the Compatibility renderer on Windows with an AMD Radeon RX 6600. Ran `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"`. Checked ZIP integrity for all 3,177 entries, extracted the release, ran the tests against its executable and PCK, then verified the Desktop copy against the tested archive. The archive had no standalone editable artwork, test profiles, gallery settings or optional image generator weights. Built-in examples and the existing pose reader remain available.
- Ran the [file tests](../README.md#verify-the-thumbnail-browser) on the extracted application at **980 × 685** and **1440 × 900**. Each size passed 57 browser checks, 5 checks in a fresh process with the same isolated test profile and 27 more Save As checks. All **178** passed. The tests exercised actual file writes, Enter in the name field, checking original hashes, separate poses, a captured movement, reloading layers and a timeline, an imported picture, cancellation, replacement, conflicting names, invalid names and paths, multi-selection, folders, package type filtering, shortcut previews and stale confirmation. Original Character, Fashion Studio, a Terrain collection and a 3D character each saved two files and reopened the second through the file reader.
- Inspected the running desktop screenshots. An early long-path confirmation pushed the buttons below the window at 980 × 685. The revised dialog scrolls the path and keeps the buttons visible. All screenshots above came from the extracted build with synthetic artwork.
- Ran `tests/v18_gallery_formats.gd` against 11 synthetic formats. All 11 passed. At each desktop size `v18_fitting.gd` passed 98 checks, `v18_alignment.gd` passed 18 and `v181_preparation.gd` passed 82. The first gallery preview took 162 and 163 ms respectively in the fitting fixture. The cache peaked at 96 items. These measurements apply to this computer and fixture.
- `v17_anatomy.gd` passed 65 and 66 checks. `v17_native_close.gd` captured, played and saved two 2D and two 3D frames, then exited normally. `v2_windows_package.gd` reported zero conversion failures. The isolated `v16_profile_upgrade.gd` seed in 1.8.1 passed 7 checks and the 1.8.2 upgrade passed 8, including reopening the previous drawing, both movements and approved artwork. All extracted runs exited successfully.
- Ran `python -B tests/verify_prepared_walk.py` and `python -B tests/verify_equipment.py` against both sizes. Seven RGBA frames matched in each walk. The equipment layers recombined exactly for all seven frames across 14 sheets per size. `python -B tests/v15_index_cleanup.py` passed its isolated fixture checks. No personal index cleanup was performed.
- Ran the [README regression list](../README.md#verify-the-studio) during development in isolated locations. The 18 headless and 22 desktop runs reported 4,246 checks with zero assertion failures. Pass 3 at 1440 × 900, learning and sprites at 1440 × 900 and game sprites at 980 × 685 exited with Windows code `0xC0000005` after reporting their passing checks. All three passed again with exit code 0 in fresh locations. The underlying shutdown issue remains unresolved. No such exit occurred in the extracted release tests.

## Limits

The grid uses file icons for formats without a picture, unavailable previews and files over 64 MiB. Welcome leaves 3D characters and body poses as icons. Use the full browser for supported 3D previews. The two-picture confirmation needs an available preview of both files. A collection or movement may show one representative picture. Continue using the export review for final layouts and file sets. No older overwritten version is restored by this update. The tests used synthetic work, isolated profiles and simulated online returns. No paid requests, new models or changes to provider safeguards were involved. Owner review of everyday usability is still outstanding.

## Delivery

| Item | Verified value |
| --- | --- |
| Desktop archive | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.2 - Portable.zip` |
| Size | 176,201,450 bytes |
| ZIP SHA-256 | `588B9E5524F27DB3965088B78027B06B3176CD2E8A02B26B7F6E38CE14B892EA` |
| EXE SHA-256 | `8A90D215251C0A10F23CF913F5C3EAB2AE75F4882CD0FC7CAC78F302B0FE83D0` |
| PCK SHA-256 | `DB46B39892C24C9B1A7B22228C8935B66BD6F82D11692ABDD63C7928B34123EC` |

Extract the ZIP into a fresh folder and open **Pixel Art Studio.exe** beside its PCK. Older shortcuts still launch their previous version. [Windows update instructions](windows-install-and-update.md)
