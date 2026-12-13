# Pixel Art Studio 1.9.0 | Windows reliability review

13 December 2026 · Windows 11 x64 · Godot 4.5.2 stable official 6ce3de25a · Compatibility renderer

## Handoff

Use **Launch isolated testing.cmd** inside a new extraction of **Pixel Art Studio 1.9.0 - Portable.zip**. The title must say **Isolated testing 1.9.0**. The normal executable opens the usual personal profile.

This release keeps the 1.8.4 artwork and animation systems. Independent owner acceptance, including ease of use and artistic quality, is still open. No later development pass is included.

## Scope and baseline

Local main, origin/main and the remote head agreed at `2232bda07c1aecf60b53c90de32bc4f4fdd7ccff`. The tracked tree was clean. There were no rollback edits to reverse. Detached comparisons stayed under the ignored build directory. No history was reset or rewritten. No personal profile, installed personal model, credential or paid service was used. Verification used separate developer homes. Deliberate restart and upgrade pairs reused only their own synthetic home.

The previous Desktop 1.8.4 archive was retained. Its 176,243,594 bytes hashed to `079067C1A493E0AE578C3398B97CA38B02E685B21A0639AC3BC58EFA0D88E7CD`. The comparison used its extracted EXE and PCK, with all 3,177 files checked against the archive. No replacement binaries were built for that comparison.

## What the earlier reports established

* [Pass 10](pass-10-completion.md) recorded a desktop Pass 6 resource warning. [1.5](v2-character-production.md) still had warnings on native close and older tests. A warning alone does not identify a crash site.
* [1.6](v2-character-continuity.md) recorded a native exit failure after all 114 Pass 2 assertions. [1.7](v17-anatomy-completion.md) reported Windows access violations after both 66 and 65 successful checks, also on a shorter render run.
* [1.8](v18-fitting-completion.md) reported 37 normal exits in 40 runs. Headless Pass 8 and continuity and windowed animation failed on exit. [1.8.1](v181-preparation-completion.md) implicated headless Passes 2 and 7, desktop Pass 8 and preparation. [1.8.2](v182-file-browser-completion.md) recorded Pass 3, learning and game sprites. [1.8.3](v183-progress-completion.md) recorded compact Passes 5 and 10.
* [1.8.4](v184-movement-completion.md) ended with Pass 9 at 1440 × 900 crashing after 141 successful checks. Its retained log also records signal 11. Earlier batches affected other tests. Those historical failures remain failures even where the next run succeeded.

## Reproduction and diagnosis

A standalone SceneTree preloaded the main scene, printed its resource path and called quit immediately. It never instantiated a drawing, a renderer view or a provider. The same script and fresh directories were used with the source executable and the original extracted Windows application. Each process returned its own native status. Minidumps, instruction registers, raw stack candidates, Godot output and process receipts stayed outside Git under `build/v190`.

| Diagnostic | Normal exits | Windows access violations |
| --- | ---: | ---: |
| 1.4 source 76ff528 | 18/18 | 0 |
| 1.5 source 868461f | 16/18 | 2 |
| 1.6 source 614f50d | 18/18 | 0 |
| 1.8.4 source 2232bda | 52/55 | 3 |
| Exact 1.8.4 portable | 49/55 | 6 |
| Constructor correction alone, source | 55/55 | 0 |

Some 1.5 and 1.6 exits logged retained resources even with status zero. The comparison shows the trigger was already present by 1.5. It does not date the first possible engine fault. No drawing or rendering was required, which rules out a dependency on a particular character, graphics workload or live background job for this reproduction.

A Windows debugger attached only to the test child captured first-chance exceptions and passed them on. The initial debug-heap trials included Pass 2 with all 114 checks followed by `0xC0000005` and a compact progress test mistakenly run headless against the original portable (one Details layout failure, then the same exit code). The Pass 2 dump had the freed-heap marker `FEEEFEEE` at RVA `0x3b52c11`, with `0x53d462` in the caller path. Ordinary-heap minimal runs put all three editor faults at `0x53d445`, with candidates `0x3b61be8`, `0x3b82fd1` and `0x6b686`. All six portable faults were at `0x4924f0`, with candidates including `0x3ea661f` and `0x2b4a2a8`. A matching public Windows symbol set was unavailable in the [4.5.2 release assets](https://github.com/godotengine/godot/releases/tag/4.5.2-stable). The trace records executable-relative addresses. Function names were inferred from surrounding code.

Four debugger traces observed the same 11 remaining scripts after cache clearing. The list began with web_image_provider (one reference) and its image_provider base (two). The faulting editor instruction reads the next link through a stale pointer. The [4.5.2 GDScript cleanup loop](https://github.com/godotengine/godot/blob/6ce3de25aa58466e14ef354703ba8d9791a417da/modules/gdscript/gdscript.cpp#L2331-L2372) advances the iterator before releasing its local script reference. That release can free the next entry. This matches the lifetime hazard described in [Godot issue 117975](https://github.com/godotengine/godot/issues/117975) and the [upstream correction](https://github.com/godotengine/godot/pull/117991).

Loading the web provider or its ComfyUI subclass reproduced retention. Offline, OpenAI, preparation canvas and artwork controls did not. Reducing methods and then removing individual constructor statements isolated the empty-ID early return. Guarding the configuration block with a positive condition let the constructor finish normally for both cases. The web service settings and ComfyUI defaults are unchanged. The retained list disappeared in the repaired probe, and six further debugger runs of Pass 2 completed all 684 assertions and exited normally. The change is in `2c9da2e`. No exception handler, process kill, shutdown delay, permanent script reference, driver change or engine replacement was used to obtain a successful exit.

This is strong evidence for an application trigger interacting with the engine's script cleanup. It does not establish the compiler's exact internal reason for retaining those references or prove that every historical warning arose from that one path. The engine itself is unchanged.

## What now happens during close

| Resource or operation | Ownership and close behavior |
| --- | --- |
| Window requests, menus and dialogs | Windows notifications defer dialog creation until the scene tree can accept children. The File menu and close controller share the review. A pending prompt, practice window or exclusive browser, guide or fitting window gets priority. Duplicate requests cannot start another close review. |
| Unsaved work and recovery | Finish the current gesture before checking dirty state. Review open editing sessions, including sprite edits. Save, discard and cancel remain distinct. A failed practice save leaves the practice window open. Complete outstanding recovery writes before cleanup. Do not discard a cancelled edit. |
| Drawing, selections, conversion and previews | Worker owners keep their input and join on teardown. Cancel outstanding conversion when closing. Selection, thumbnail, recent-artwork, preview and piece-dialog work is bounded by the owning UI lifetime. Keep texture assignment and rendering updates on the main thread. |
| Library, reusable pieces, special studios, exports | Wait for write-producing work and its completion handlers. Synchronize pending index entries before exit. Thumbnail readers can overlap saves on Windows. The file test below covers that race. |
| Playback, 2D pieces, 3D models, skeletons and capture | Stop timeline playback. Ask in-flight pose and render work to finish or cancel, then wait for completion before allowing the scene tree to dispose views, textures, rigs and caches. Keep previews separate from saved pictures. |
| Online, offline and server jobs | Offer to keep waiting. Explain that stopping a submitted online request can still incur a charge and that a server workflow may continue. Only cancel the original job if still active. Drain received pictures and GIF history writes. An unsaved result blocks close, replacement and unconfirmed rejection. |
| Installation and subprocesses | Stop queued transfers and cancel the active transfer. Wait for child exit before clearing the partial file. Allow verified package work to finish. Local rendering uses the existing provider stop path. Terminating an explicitly cancelled job child is separate from exiting the studio, which always uses its ordinary quit path. |
| Signals, timers, deferred work and caches | Keep processing during the drain so callbacks can finish and update dirty state. Block conflicting input, restore it after waiting and check again for dialogs. After 30 seconds the application remains open and explains pending work. The owner nodes join workers on exit. Existing last-window cleanup releases shared icon, font, demonstration and anatomy caches. |

The review covered worker creation and join sites, process pipes, downloads, deferred callbacks, timers, dialog ownership and existing exit handlers. Corrections in `fec9f25` and `3cb1439` concentrated on the top-level order, provider results, practice and profile boundaries. The drain timeout is a safeguard. The checks did not deliberately stall every type of worker for 30 seconds.


## File reliability and isolation

Repeated Pass 9 testing exposed a second issue. Replacing an imported copy intermittently returned FAILED. The hash of the separate original stayed unchanged. This appeared both inside the restricted process and in an ordinary source run. A controlled reader holding the destination for 45 ms reproduced the failure in source and the first candidate package in about 3 ms. Windows prevents some renames while a reader is open. [Godot's Windows implementation](https://github.com/godotengine/godot/blob/6ce3de25aa58466e14ef354703ba8d9791a417da/drivers/windows/dir_access_windows.cpp#L254-L295) returns a generic failure for this path. The specific reader in every earlier occurrence cannot be identified retrospectively.

Commit `29fb65e` allows two more attempts to rename the completed temporary file on Windows, with waits of 64 and 128 ms. This applies only after a failure with both files present. The save stops retrying if the recorded destination digest changes or becomes unavailable. The image writer and any generation job run only once. The first repaired source probe completed after 68 ms. A persistent reader caused an error after 198 ms, with the original hash intact, no stray temporary file and a working subsequent save. Timing varies with disk access, hashing and scheduling. This is a limited response to short read locks. It does not guarantee safe simultaneous editing from separate processes or a transactional filesystem after power loss.

The isolated launcher uses a version-specific location and refuses ambiguous startup paths. The file picker checks the test root and linked paths, omits ordinary system locations and keeps saves in that profile. Practice and palettes use their assigned home too. The profile checks exercised an attempted outside save, traversal, blank history, zero allowance, no account secret, empty recent items, recovery and library, test-only settings and a restart. This restriction applies inside the studio. It provides no Windows account security boundary. Do not point the folder at personal data or put links to personal files inside it.

### Start an independent test

1. Right-click the ZIP on the Desktop. Choose **Extract All** and a new folder. Leave 1.8.4 in place.
2. Double-click **Launch isolated testing.cmd**. Check **Isolated testing 1.9.0** in the title. The first session starts blank. Later launches return to the same test work. The regular EXE and standard source launcher still use your usual profile.
3. Open **File → Artwork and app folders**. The test root is `%LOCALAPPDATA%\Pixel Art Studio Testing\1.9.0`. Use **Open folder in Explorer** to put copies in **Artwork**. Test work, library, recent paths, settings, credentials, Academy, recovery and History belong to this test profile.
4. To reuse offline models, copy the matching model file from the usual offline models folder into the test Artwork folder. Choose **Create Artwork → Offline AI**, select the matching model and **Install from a file**. The same approach works for a matching existing runtime ZIP. Allow disk space for the copy and the separate installation. Verification still applies. No personal directory is linked, moved, automatically imported or cleared.
5. Close with **File → Close Pixel Art Studio**, the title-bar X or Alt+F4. Resolve an open dialog or practice window first. Save preserves edits, Cancel returns to the work, and Discard gives up unsaved edits. If a file stays busy, keep the work open and choose **Save As**. For a submitted online job choose **Keep waiting** if you want the returned picture. A provider can still charge after you stop waiting.

## Investigation and non-acceptance runs

[Investigation records](v190-investigation.csv) include diagnostic comparisons, incomplete trials, old binaries and earlier candidates. A successful line printed before a crash was counted as a failure. The following explains the failed tests and setup issues, including those that produced a zero status.

* Debugger setup used an initial debug heap and ordinary-heap comparisons. A reused output name prevented a second early diagnostic invocation. One generated test name contained a Windows-invalid colon. An early breakpoint needed rearming. Ten early script-only probes incorrectly treated a script type as a scene instance when reading its resource path. These failed probes provided no evidence of cleanup. Later probes printed the script reference instead. The original 13 native crash captures comprise two initial runs, two 1.5 runs and nine minimal 1.8.4 runs.
* An early desktop Pass 3 run reached a frame cap without finishing the assertions. It returned zero with a resource warning. Removing the artificial desktop cutoffs on Passes 3 and 4 lets the harness finish its own work. A separate wall-clock watchdog reports unfinished tests. An early notification test used an unqualified constant. After that correction, save and recovery really did fail to add a dialog during scene traversal. The deferred close fixed the issue. An overlapping fitting dialog produced an exclusive-window error despite an exit of zero. The close controller now respects the active window.
* In development the playback and export fixtures passed an untyped frame list, two acquisitions lacked the expected simulation or pose setup, and the compact progress test ran in an unsuitable headless layout. The corrected fixtures use the typed project, real approval path with a simulated response, an explicit arm binding and a window for layout checks. The first independent equipment checker was pointed at the alignment fixture instead of the fitting output. It succeeded against the actual export.
* Two initial isolated CPU probes detected different slash conventions for the identical test home. The desktop sandbox also could not create a shader cache. The wrapper now gives the application absolute paths with forward slashes and runs the CPU stop test headless. A real CPU step, child termination and temporary folder cleanup were verified.
* The first supplemental network-isolated Pass 9 stage omitted the Godot export helper. A later temporary stage lacked the old drawing fixture. One diagnostic combined an installed model with the unavailable-model assertion. Those setup errors are separate from the imported-copy save race above. Granting more rights to the disposable test folder alone did not resolve that race. The 45 ms reader test identified a reproducible failure. Complete staged assets and the guarded save passed in the previously failing location.
* A supplemental run of the source-only Pass 9 script against a packed project produced a relative output path. The studio rejected that profile. The test continued into an uninitialized library. The initial run and two debugging runs exited with an access violation at startup, with two additional dumps at RVA `0x13e1d8f`, read address `0x160`. The instrumented test reported a null library before continuing. Stopping on that condition returned the intended code 2. With absolute paths the same package completed all 141 checks. Commit `e48b3f7` now requires an explicit receipt directory and the original version-one fixture for packaged Pass 9, and stops before library use on failed initialization. No test was removed. This external script is excluded from the shipped project.
* The first save-lock regression deliberately failed twice per build before the repair. The first 108-cycle run used candidate `7241860`. A further 108-cycle run and a 40-command batch spanned a source edit while the earlier portable stayed unchanged. They are development evidence only. The release results below use a fresh batch on a fixed tree.
* During additional sandbox testing a Pass 8 process lost read access to the staged scene and scripts as a second temporary security principal was being removed from the same parent directory. The files were still present. An independent directory with the verified model, staged scene and scripts removed this interference. Windows also denied requests for standard Desktop, Pictures, Documents and Downloads locations inside restricted legacy browser tests. These known-folder diagnostics are counted in the CSV. Ordinary desktop and owner-profile runs were checked separately.
* A controlled negative-status probe found that the initial command file could report zero on a negative native status. The runner always recorded the application directly. The corrected launcher preserves the signed result, including after its error message. The fixture returns 0, 1, 2 and the signed value for `0xC0000005`. All four propagated correctly. The check uses a stand-in process and does not crash the studio.


## Release verification

[Windows results by process](v190-windows-runs.csv) identify the tested version, code revision, scenario, size, route, time, exit code, crash, timeout, diagnostics, observed child processes and check result. An exit of zero without the expected conclusion is insufficient. A process still running after a timeout is a failure. The normal desktop runner does not kill it. Child counts are sampled for each test process tree. Very short-lived descendants can escape sampling. Tests that control a model child additionally check its actual PID.

The final handoff uses the Windows EXE and PCK built from `29fb65ec72ba0df0799dc799fb2ecabf8cb83ba3`. The only changed archive entry at `be2d19401ff9130923ee6930779974ac13c32575` is the launcher. Runs labelled stable used the identical engine, project and bundled assets from the prior ZIP. Runs labelled handoff used the final extraction. The earlier binary with the locked-save failure is excluded from these results.

### How to repeat the checks

Use [the README commands](../README.md#verify-the-studio) with Godot 4.5.2. The runner uses the native EXE with separate stdout and log files so it can inspect the actual exit. Use new absolute test homes for all launches, except the deliberate synthetic restart and upgrade pairs. Add `-- --testing-profile --artwork-home <new-home>` after engine arguments, merging existing user flags after the same separator.

The stress driver needs Python with psutil on Windows, a complete extracted folder and the preverified CPU archive. It starts one source and one package process at a time, with separate per-run files. It reports any failed assertion, missing completion, log error, crash, lingering child or timeout. Use a new reports directory on every invocation.

```powershell
python -B tests/v190_acceptance.py --portable $extracted --runtime $cpuZip --reports $newReports --package-commit be2d19401ff9130923ee6930779974ac13c32575
```

Additional commands and inputs used in this review follow.

* `Godot_v4.5.2-stable_win64.exe --headless --path . --quit-after 3`, the README source list and `python -B tests/v15_index_cleanup.py`. Pass 10 also ran with `--photo` and the existing Grand Prismatic JPEG. The large Pass 9 and anatomy options were included. The packaged Pass 9 run used `--receipt` and `--legacy-fixture` pointing to a new output folder and the repository's original two-layer drawing.
* `--script` with `tests/v190_preload.gd`, `v190_profile.gd`, `v190_save_lock.gd` and `v190_shutdown.gd`. Profile tests used a synthetic LOCALAPPDATA, `--owner-test` and a unique receipt location. Additional cases were `--scenario history-error --method File` and the actual offline CPU case `--scenario local --method File --model-store <developer-cpu-store>`.
* Portable suites included `v2_windows_package`, `v16_profile_upgrade`, `v17_native_close --render`, `v17_anatomy`, `v18_gallery_formats`, `v18_alignment`, `v18_fitting`, `v181_preparation`, `v182_files` with separate restart, `v182_save_as`, `v183_progress`, `v184_movement`, `v184_art` and `v184_connected`. The last two consume the previous preparation receipts and the detailed Trail Scout asset. The compatibility seed ran from the real 1.8.4 archive, then 1.9 opened that synthetic profile.
* `python -B tests/v181_model_probe.py` checked the developer model and runtime files. `tests/windows_offline_verification.py` provided a temporary Windows AppContainer with zero network capabilities. The local harness used staged byte-identical EXE/PCK copies, unique receipts, normalized paths and temporary write access for the test output. SD 1.5 and SDXL ran via Vulkan, with separate CPU cancellation and close checks. The legacy real-model extensions used staged source. The local HTTP test used the scripted ComfyUI counterpart, an ephemeral loopback port and the 64 × 128 courier.
* Independent checks used `verify_artwork_package.py` for the atlas, transfer and backup, `pass_9_godot.gd` in a new project, `node tests/pass_9_browser.mjs` and `node tests/v16_export_browser.mjs` for local Chrome and Phaser, and `verify_prepared_walk.py`, `verify_equipment.py`, `verify_animated_png.py` and `verify_v184.py` for both desktop sizes.
* Build command was `powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"`. All 134 tracked source, asset, import helper and project/export inputs checked against the staging tree matched. The final ZIP was repacked with the corrected launcher. Every archive member was compared with its predecessor, then with its newly extracted file. The EXE reports Windows file and product version 1.9.0.0.


### Regression results

| Checks on the release code | Result |
| --- | --- |
| README suites, Passes 1–10 including 4B, conversion, learning, animation, game sprites, production, continuity and anatomy | 18 headless and 22 windowed runs. All 4,246 assertions passed and all processes exited zero. |
| Additional repeats, including historically affected commands, all three photo runs and compact progress | 15 runs, 1,322 checks passed. One previously used receipt name stopped scheduling before a new Pass 8 process could start. The remaining tests used separate size-specific names. |
| Headless load-only reproduction | 55/55 source and 55/55 portable clean, separately from desktop acceptance. Both three-frame smoke runs and the provider initialization checks passed. |
| Library import, save and export | Four complete Pass 9 runs per build with 1,058 combined checks, including both desktop sizes and headless. The final ZIP extraction passed five more runs including three headless, 622 checks. |
| Extended Windows tests | 27 invocations including the previous-build seed. 1,084 numbered checks including seven on the seed, plus the conversion, 11-format gallery and native rendering checks. All processes exited zero. |
| AI result protection | Both builds passed 12 checks per run for keeping a request running, an unreadable History index, preventing replacement, cancelling rejection, saving separate pixels and explicit dismissal. |
| Profile and locked-file checks | 19 profile checks and eight file checks per build. The final extraction repeated both successfully. |
| Provider and offline checks | The scripted loopback ComfyUI contract passed 85 checks. Genuine offline extensions for 4B and Passes 5–9 passed 27, 120, 237, 98, 199 and 126 checks. Eighty known-folder errors came from the five restricted legacy browser tests. No assertions failed. |

On this computer the processor was an AMD Ryzen 5 5600G with 31.4 GiB of available system RAM reported by the test, and the graphics device was an AMD Radeon RX 6600. The studio used OpenGL Compatibility. Optional local model checks used Vulkan or CPU explicitly. The network-isolated processes reported zero capabilities. Both models completed drawing and editing, saving results to local History. Both passed 16 additional part and repair checks each. Cancellation stopped the real CPU job. A separate close from step 1 of 12 checked the job PID and the scratch directory after cancellation. The latter repeat passed seven checks. No live provider account, billable request, remote billing settlement or real transfer interruption was tested. Simulated online results, synthetic keys, loopback responses and a substitute download process are identified separately from the real worker, local package validation, CPU and GPU tests.

### Coverage and data checks

* The desktop matrix covers immediate startup, idle Welcome, a full 22-stop workspace tour and six tours in one session, saved work, save, discard, cancel and retry, checkpoint creation, thumbnails, library indexing, conversion, outstanding and arriving simulated requests, History writes, local package installation, transfer cancellation, playback, export, Academy, preparation, fitting, active and completed rendering, 2D and 3D capture and two specialty destinations. The repeated tour exercised 132 workspace visits per extended run. These sessions measure repeated navigation. Multi-day operation remains untested.
* Each matrix includes 36 File menu signal activations, 36 window close notifications delivered by the harness and 36 programmatic close-controller calls. All go through the application close path. The tests do not count a script's direct SceneTree quit as a normal desktop close. Actual operating-system input is separate.
* Save cases checked reopened editable drawings and revision hashes. Cancel preserved the edit and original before the later save. Discard left the saved revision intact. Independent reads checked 28 saved drawings, 68 index links and their bytes, eight reopened simulated History pictures, four two-frame animated PNGs, 16 pose and motion files and four practice drawings per complete matrix. Partial downloads were removed. The independent file counts complement the in-app checks.
* The upgrade fixture retained the older drawing, approved artwork, both movements, recent list, guidance choice, History pixels and instructions, allowance, usage and custom prompt. Save As, Gallery restart and connected-character tests checked original preservation, layers, joint connections, fitted equipment and overlap settings. The invalid connection case could not replace a good file.
* The independent atlas reader saw four artworks, three tiles and ten PNG files. The transfer carried nine files and the backup eleven. The independent Godot project played two movements with three and two timed frames. The browser consumers exercised actual Phaser animation, repeats, pivot, website images, interface slices and terrain. Both window sizes passed seven-frame preparation and 14-sheet equipment comparisons. Animated 2D and 3D pictures retained transparency and 110, 110 and 175 ms timing. Wave, Walk, Run, Sit, Crouch, Lantern and 3D Run matched their sheet pixels and durations.
* Manual artwork, layers, masks, selections, palettes, references, independent dimensions through 4,096 per side, conversion, reusable pieces, history, GIFs, AI edits, prompt settings, spending limits, directional references and frame preservation remain in their existing systems. The character, Fashion, animation, anatomy, terrain, tiles, sections, other specialist studios, library, Academy, help, backup and export workflows remain accessible. Real local MediaPipe posture detection used the licensed test photograph. No creative module, provider or editable format was removed.

### Visual scope and remaining limits

The tests used the existing [1.8.4 review artwork and provenance](v184-movement-completion.md), including the detailed Trail Scout and the licensed 3D material. Checks covered 64 × 128, 128 × 256, 256 × 512, 512 × 1024 and 1024 × 1024. I inspected the Scout at rest and equipped, plus the front layered and 3D examples. The four inspected images matched byte for byte after the file repair. The Scout retained the coat trim, boots and overall silhouette. The shoulder attachment and lantern were visible. The layered front example still had a visible shoulder seam and a sharply angled elbow. The 3D comparison showed a different arm angle and leg position. An image match establishes preservation only. It cannot determine natural movement or usability for a first-time artist. No new art or deformation work was commissioned.

The sample covers this Windows machine, its driver and the recorded cases. It cannot rule out all future faults, simultaneous external edits, power loss, different hardware or server-side results after a remote cancellation. Reported static memory of zero in an exported Godot build is an unavailable metric. The Windows build remains unsigned. Owner review remains independent.


## Acceptance decision and delivery

The final **108/108** desktop closes at the handoff revision passed 1,236 checks. Each build ran 27 scenarios at 1440 × 900 and the same 27 at 980 × 685. There were **zero failed assertions, crashes, timeouts, log errors, resource warnings or observed surviving children in that matrix**. The preceding 108 runs against the identical program before the launcher-only correction also passed. The separate final headless reproduction had zero failures in 110 runs. All 453 process records in the release ledger returned zero, without failed assertions or lingering observed children. The known restricted-folder messages above are the only release ledger diagnostics. The 919 investigation and comparison records remain separate.

I used real Windows controls on the exact final extraction. The packaged command file opened the empty 1.9.0 testing profile at 1440 × 900 and **File → Close Pixel Art Studio** exited normally. In a separate 980 × 685 window I created a transparent 32 × 32 drawing, painted a pixel, clicked X, selected Cancel and confirmed the edit was visible. I clicked X again, saved through the thumbnail browser and let the studio close. At 1440 × 900 I reopened the drawing from Welcome, saw the saved pixel on the editable layer and used Alt+F4. All three exited zero. The earlier source walkthrough also closed the live 3D view with Alt+F4. Discard was exercised on synthetic revisions through the automated close prompt.

The reproduced shutdown failure and transient save issue meet the defined release criteria on the tested computer. This is a finite verification result. Independent owner testing can begin.

| Delivered item | Verified value |
| --- | --- |
| Windows Desktop | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.9.0 - Portable.zip` |
| Size | 180,434,315 bytes |
| ZIP SHA-256 | `0E22F317A8489C7B3D7B30A96F4EE775515928130D6C96E6CDC421AB3E38B24B` |
| Package commit on main | `be2d19401ff9130923ee6930779974ac13c32575` |
| EXE SHA-256 | `76A59A716993B7B44F6ACB5D1EED21A8F3260B77126B5BAF24F7FC1DEAD349A3` |
| PCK SHA-256 | `47C4F9DC9E08D2189E32B5098A2407CD4B381F3C864A9EB627493668C4CCC694` |

After copying to the Desktop I verified SHA-256, ZIP CRCs and all 3,178 files against the exact tested extraction. The previous 1.8.4 archive retained its original digest. The documentation commit containing these receipts changes no program files. No installation, personal migration, hosting change or further product pass was performed.
