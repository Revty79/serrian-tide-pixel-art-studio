# Pass 1 completion report

The prototype lives in `D:\serrian-tide-pixel-art-studio` on `main`. The [launch instructions](../README.md#launch-on-windows) cover the local launcher and a fresh Godot setup.

## Completed

| Area | Result |
| --- | --- |
| Welcome | New artwork, open a saved project, import PNG, enter the Character Builder, open the layered example, or read the optional quick-start guide. |
| Drawing | Pencil, eraser, connected-area fill, visible-color picker, straight line, and outline or filled rectangle. |
| Canvas | Nearest-neighbor rendering, transparency checkerboard, zoom, pan, fit, grid, dimensions, and cursor coordinates. The workspace panels can be resized with their dividers. |
| Layers | Select, add, rename, hide, reorder, and remove layers. Undo and redo cover artwork edits and layer changes. |
| Local files | Save and reopen editable projects, import PNG as a new artwork document, and export visible layers to PNG with transparency. The studio warns before replacing or closing unsaved artwork and asks before removing a layer. |
| Navigation | All ten workspaces open from the navigation bar. The app runs independently of the other Serrian Tide projects. |

## Demonstrations

- Character Builder assembles a temporary fantasy figure from independently rendered, transparent body, hair, clothing, armor, and weapon images. Appearance and equipment changes update the preview immediately.
- The timeline has three selectable sample frames. Its selection is scoped to the preview.
- Animation Studio, Equipment Studio, Creature Studio, Terrain and Tilesets, Object Studio, Effects Studio, Icon Studio, and Asset Library open labeled workspace previews.

## Verification

| Check | Actual result |
| --- | --- |
| Godot launch check | Godot 4.5.2 Compatibility project initialized and exited cleanly. |
| Automated Pass 1 suite | 93 checks passed. Coverage includes presets, non-square sizes, the 1024 × 1024 fill, drawing tools, layer undo and redo, file commands, project round-trip, PNG transparency, character choices, and navigation. |
| Windows desktop smoke test | Launched using the supplied launcher, opened the example, created a transparent 32 × 32 drawing, drew a stroke, undid and redid it, added a layer, and saved. Exported and re-imported the PNG, observed the unsaved-changes prompt, and reopened the editable project with both layers. Opened the Animation Studio preview and quick-start guide and observed the Character Builder respond to a skin-color selection. |
| Inspection of the desktop export | The saved project listed two layers. The 32 × 32 PNG had alpha 0 at an empty corner and alpha 255 on the stroke. |

Launch and suite commands, run from the repository root:

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
```

Desktop captures show the [welcome screen](screenshots/welcome.jpg), [drawing workspace](screenshots/draw-artwork.jpg), and [Character Builder](screenshots/character-builder.jpg).

## Decisions and limits

- Godot 4.5.2, GDScript, and the Compatibility renderer power the prototype. The Windows launcher runs the project with a local standard Godot executable. Windows is the verified platform.
- The prototype handles one active artwork document with up to 32 layers. Each canvas side can range from 1 to 1024 pixels. The presets are available to every drawing.
- Editable projects use a versioned `.pixelstudio` file containing dimensions, layer order, names, visibility, selection, and lossless PNG data for each layer. Undo history is bounded and lives in the current session.
- Character choices live in the current session. Demo artwork is temporary. The timeline and future workspaces are limited to the previews described above.
- Desktop testing found a new-artwork dialog sizing problem. The corrected dialog and guide both fit within the tested Windows window. No requirement deviations or open defects were observed in the verified workflows.
