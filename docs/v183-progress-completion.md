# Pixel Art Studio 1.8.3 · Creation progress and cancellation

December 12, 2026 · Windows x64 · Single portable ZIP

## Find the bar

In **Create Artwork → Offline AI**, select an installed model and choose **Make a test picture**. Watch the strip directly under the studio tabs. It shows up for local generation, edits, online pictures and animations after approval, and local picture conversion. Switch to another workspace and the same strip stays visible. **Show** returns to Create Artwork. **Details** gives the full status. After 15 seconds without a change, the strip shows how long it has been since the last progress update.

![The real CPU model test with Cancel on the right](screenshots/v183-progress/cpu-test.png)

The three stages are preparation, creation and finishing. For a measured stage the bar fills as the local model reports steps. Each stage has its own denominator. A picture at 50% of the drawing steps may take longer than half the elapsed time to finish. Opening the final picture and saving it to History can also take time. **Ready** appears after the preview and history work succeeds. If something prevents that, use **Details** to see the problem. **Dismiss** hides the finished status and keeps the result available.

| Real local generation | Real local reference edit |
| --- | --- |
| ![Six of twelve steps](screenshots/v183-progress/local.png) | ![Three of seven steps](screenshots/v183-progress/edit.png) |

The previous picture can remain in the preview while the new request runs. Measurement comes from the selected runtime's progress output. The studio reads the streams without blocking the editor and keeps only a short fragment between reads. Progress text in the interface uses fixed labels and measured counts. It does not include the submitted description, credentials, paths or the runtime's log.

## Cancel safely

- For a local request, choose **Cancel** in the bar. The studio waits for preparation or the active local process to end before it confirms **Stopped**. It preserves the open drawing and previous result. While saving returned work to History, the bar removes the cancellation control.
- A remote provider may still finish a request and charge for it. **Stop waiting** displays a confirmation. You can keep waiting without sending a second request. Rejection and uncertain billing retain their existing spending rules. The bar does not send retries or switch providers.
- A moving bar without a count indicates that the studio is waiting for the next measurable event. Services can report a queue, processing or download stage without supplying a percentage. A live elapsed clock alone cannot establish how much computation has completed.

![Simulated remote wait and cancellation confirmation from Draw Artwork](screenshots/v183-progress/simulated-stop.png)

## Verification

The [progress tests](../README.md#verify-creation-progress) used isolated test homes and synthetic inputs. No paid requests, personal keys or personal artwork were used. The genuine model runs used the developer's verified Windows model stores under a Windows AppContainer with zero network capabilities. The test EXE and PCK hashes match the release. The graphics card was an AMD Radeon RX 6600. Timings include competing desktop activity and are observations from individual runs.

| Real request in the packaged application | Observed progress | Result |
| --- | --- | --- |
| Stable Diffusion 1.5, CPU, Make a test picture | Step 1 of 12 after 15.18 s | Canceled from Draw Artwork. The studio confirmed exit after 44 ms in this run. No partial result, active process, busy flag or changed drawing remained. |
| Stable Diffusion 1.5, Vulkan, 512 × 512 | 12 drawing steps | 15.89 s to preview and history |
| Stable Diffusion 1.5, Vulkan, reference edit | 7 drawing steps | 34.71 s to preview and history |
| Stable Diffusion XL, Vulkan, 1024 × 1024 | 12 drawing steps, 49 finishing steps | 125.96 s to preview and history |
| Stable Diffusion XL, Vulkan, reference edit | 49 preparation steps, 7 drawing steps, 49 finishing steps | 44.97 s to preview and history |

The CPU check exercised the callback used by **Make a test picture** and stopped the job after a real step. It did not measure a full CPU generation. An additional CPU cancellation check used a normal description. The graphics tests covered the 1.5 model on the desktop and XL headlessly. Windows denied Godot's shader cache directory in the restricted desktop runs. They rendered the UI, completed their checks and exited normally. No image generator models were added to the ZIP.

- Ran `tests/v183_progress.gd` on the extracted application at 980 × 685 and 1440 × 900. Each passed 31 checks. These used controlled simulated replies, including an advanced silence timer, to check approval, a long wait, measured steps, handling an unrelated provider event, confirmation, rejection, uncertain charges, recovery, cancellation and conversion. No live paid service was tested.
- The [README regression list](../README.md#verify-the-studio) reported 4,246 checks and zero assertion failures in 18 headless and 22 desktop runs during development. Passes 5 and 10 at 980 × 685 exited with `0xC0000005` after reporting their passing checks. Both reruns exited normally in fresh test homes. The intermittent shutdown issue remains unresolved.
- On the extracted application, `v182_files.gd`, its restart check and `v182_save_as.gd` passed all 178 file checks across the two window sizes. At each size, `v181_preparation.gd` passed 82, `v18_alignment.gd` passed 18 and `v18_fitting.gd` passed 98. `v17_anatomy.gd` passed 65 and 66 respectively. `v17_native_close.gd` and `v2_windows_package.gd` passed. `v18_gallery_formats.gd` verified all 11 fixtures. `python -B tests/verify_prepared_walk.py` and `python -B tests/verify_equipment.py` verified both sets of exported pictures. The `v16_profile_upgrade.gd` 1.8.2 seed passed 7 checks and its 1.8.3 upgrade passed 8. No extracted application test crashed.

## Windows delivery

Built with Godot 4.5.2 using `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/build_windows.ps1 -PoseRuntime "build/anatomy/Pose recognition"`. All 3,177 files in the Desktop ZIP matched the clean extracted copy byte for byte. The packaged pose reader still accounts for 3,170 files. It stays in the same ZIP and needs no separate installation. Extraction can still take time. The update does not replace a running 1.8.2 session. Close the old program after saving your work, then launch the new executable. [Windows instructions](windows-install-and-update.md)

| Item | Verified value |
| --- | --- |
| Desktop archive | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.8.3 - Portable.zip` |
| Size | 176,212,586 bytes |
| ZIP SHA-256 | `5E58EBB923E0DC0374699FC752C41ADF7720E601D3BE960141A731EB3BC92A5A` |
| EXE SHA-256 | `2AC7F7F895206A2C1E297AE26BC63E5271458694F41E6C10B6D6C6BA3229AA41` |
| PCK SHA-256 | `4DD974BF7AA74F3BD3C8BA919C8002D6A2458022BDA8804112F33A6425C42A1C` |

The observations cover task feedback and file handling. Owner assessment of the interface and artwork quality remains open.
