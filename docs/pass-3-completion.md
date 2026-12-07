# Pass 3 completion report

Verified on December 7, 2026 in the Windows desktop application with Godot 4.5.2, the Compatibility renderer, and an AMD Radeon RX 6600.

## What shipped

- **Original Character** starts with an empty drawing. Its six steps lay out editable shapes, guide changes to proportions and pose, join the shapes and outline the body, fill parts with colors, add local lighting, and review the finished drawing. Shape adjustments change the actual painted result. A removable guide and before-and-after lighting preview help users see the effects.
- A `.pixelbuild` file saves the editable shapes and painted layers together. Reopen the file to continue changing the character. **Make a variation** gives those choices a separate file. **Make a drawing copy** lets the user paint individual pixels in Draw Artwork. **Save finished picture** exports a transparent PNG.
- **Fashion Studio** keeps the existing artwork, clothing and equipment choices, live previews, undo and redo, `.pixelcharacter` files, independent variations, editable drawing copies, and transparent PNG export. The original drawing editor and demonstration artwork remain available. Welcome labels the future creation methods **Coming later**.
- Draw Artwork accepts independent widths and heights from 1 to 4,096 pixels. New drawing presets include 2,048 and 4,096 pixels. Zoom changes the view. **Size & space** opens separate previews for scaling drawn pixels, adding space or cropping the canvas, and choosing the dimensions of a finished PNG copy.

## Windows desktop walkthrough

The graphical test ran through the studio's scenes and controls using the desktop renderer. It drove buttons through Godot's input system and supplied test file paths to the file pickers. It verified source data and pixel output across save, reopen, duplicate, and manual drawing copy. The captures show the artwork rendered by the application.

| Step | What the walkthrough exercised | Capture |
| --- | --- | --- |
| Start | Opened a blank 128 × 192 drawing and chose to lay out the first shapes. | [Blank drawing](screenshots/pass-3/01-blank.jpg) |
| Body shape | Moved, widened, and tilted the arms with matching changes on the opposite side. Checked undo and redo. | [Editable body shapes](screenshots/pass-3/02-shapes.jpg) |
| Outline | Joined the body parts and added a two-pixel outline. | [Outlined character](screenshots/pass-3/03-outline.jpg) |
| Colors | Applied a matching palette, then filled one hand with a custom color. | [Colored character](screenshots/pass-3/04-colors.jpg) |
| Light | Applied light from the upper right and checked that changing the direction changed the pixels. | [Highlights and shading](screenshots/pass-3/05-light.jpg) |
| Finish | Saved the editable creation, verified all twelve layers and the transparent export, and reopened and varied the example. | [Saved Harbor Sentinel](screenshots/pass-3/06-saved.jpg) |
| Large drawing | Checked a 4,096 × 4,096 drawing with a stroke crossing a 512-pixel display boundary. | [Large drawing at 400%](screenshots/pass-3/07-large-edit.jpg) |
| Export size | Previewed a 24 × 20 copy of a 12 × 10 drawing and verified that the original kept its dimensions. | [Separate export size](screenshots/pass-3/08-size-options.jpg) |

## Verification commands

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_3.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
```

The startup check exited successfully. Pass 1 passed all 96 checks, Pass 2 passed all 114, and Pass 3 passed all 65 headless checks and all 74 desktop checks at each window size. The regressions covered existing `.pixelstudio` and `.pixelcharacter` files. Pass 3 also covered separate resize and export behavior, maximum-size PNG import through the studio, an independently sized 4,096 × 257 drawing, and memory limits.

## Measured performance

These are observations from the 1,440 × 900 Windows walkthrough. Save, reopen, and export used a 4,096 × 4,096 drawing with two lightly painted layers and an empty layer. Godot's tracked peak represents engine allocations across the full walkthrough, including the four-layer test. Windows process memory and GPU memory were outside the measurement.

| Operation or allocation | Observed |
| --- | --- |
| First edit at 4,096 × 4,096, including first layer allocation | 11 ms |
| Save editable project | 1,813 ms |
| Reopen editable project | 304 ms |
| Export a transparent PNG | 1,055 ms |
| First fill of an empty 4,096 × 4,096 layer | 20 ms |
| 64 pencil strokes on a 64 × 64 drawing | 17 ms total |
| Two painted layer buffers | 128 MiB |
| Recorded pixel history after the sample strokes | 0.031 MiB |
| Godot tracked allocation peak for the full run | 364.0 MiB |

## Resource limits and design decisions

- Large drawings allocate pixel storage when a layer is first painted. The display rebuilds the affected 512-pixel sections. Drawing history records changed 64-pixel blocks and retains up to 48 actions or 96 MiB, whichever is reached first. Closing a drawing ends its undo history. Resizing can be declined if the studio cannot preserve the previous pixels in Undo.
- A 4,096 × 4,096 layer uses 64 MiB of pixel buffers. Four painted layers fit under the 256 MiB limit for a drawing, subject to the computer's available memory. The studio allows up to 32 layer entries, including empty ones. The test allocated four maximum-size buffers and checked that a fifth was refused with an explanation. The timed save and reopen used two lightly painted layers.
- The new drawing file format writes one layer image at a time and still opens existing drawing files. The project file is replaced only after the new write completes. PNG export can use additional temporary memory for the full picture.
- The guided character uses eleven adjustable parts with preliminary proportions. At typical sizes the manual drawing copy retains those eleven individual layers plus the outline. At larger sizes it groups the parts into lower body, upper body, and head layers, with a separate outline. The character source keeps each shape editable individually.

## Current boundaries

The guide produces a simple human form with front and slight side turns and bands of light and shade. Face and clothing details can be painted in Draw Artwork. Changes painted in that independent copy are saved with the copy. Clothing and equipment fitted to arbitrary original bodies, AI, and picture or sketch conversion remain future work. The proportion options and demonstration character are provisional artwork choices.

The walkthrough used Windows and an automated test. Owner review of the artistic result and first-time usability remains open. This concludes Pass 3.
