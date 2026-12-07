# Pixel Art Studio

A standalone desktop studio for drawing pixel art and building original characters from editable shapes. It runs locally in Godot 4 with the Compatibility renderer.

## Launch on Windows

On the development computer, double-click **Launch Pixel Art Studio.cmd** in this folder. The launcher uses the standard Godot 4.5.2 executable already set up in `.tools`.

On another computer, download and extract the **standard** Windows x86-64 build. Place `Godot_v4.5.2-stable_win64.exe` in a `.tools` folder next to the launcher. [Godot 4.5.2 downloads](https://godotengine.org/download/archive/4.5.2-stable/)

You can also point Godot directly at the project from PowerShell.

```powershell
Set-Location 'D:\serrian-tide-pixel-art-studio'
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path .
```

## Create an original character

- Choose **Create an original character** on Welcome. Set the drawing size, choose proportions and a view, then choose **Lay out starting shapes**.
- Select or drag a part, then adjust its size or tilt. **Match the opposite side** mirrors changes where appropriate. Continue through the outline, colors, and light steps.
- Choose **Save editable creation** to save the construction and layers together in a `.pixelbuild` file. Choose **Make a drawing copy** to paint individual pixels, **Make a variation** to keep a separate construction, or **Save finished picture** for a transparent PNG.

## Dress a character in Fashion Studio

- Open **Fashion Studio** to customize a character with the available hair, outfits, and equipment. The guided suggestions and individual choices are both available.
- Existing `.pixelcharacter` files open in Fashion Studio. Save your selections, make a separate variation or drawing copy, or export a transparent picture.

## Draw from scratch

- Choose **Draw from scratch** for a transparent drawing or **Open example** to explore the five layers of *Moonrise at Alder Reach*.
- Choose a drawing tool on the left and a color and layer on the right. Drag the panel dividers to adjust the workspace.
- Scroll to look closer, hold **Space** and drag to move around, and use **Fit View** to see the entire drawing. **Grid** shows pixel edges when you look closely.
- **Save** writes an editable `.pixelstudio` file. **Save Finished Image** writes a separate picture of the visible layers and keeps transparent areas. The file chooser initially opens in the studio's local **Artwork** folder.
- **Size & space** previews changes to the drawn pixels, space around them, or a separate finished picture. Scroll to look closer without affecting the drawing.
- **Quick start** opens the optional guide. Turn off **Show extra guidance** there to hide extra drawing and Fashion Studio hints.

Fashion Studio uses temporary demonstration artwork. The Draw Artwork timeline has selectable sample frames. Future creation methods, including **Create with AI**, are labeled **Coming later** on Welcome.

The engine supports 1 to 4,096 pixels per side. The amount of painted artwork and undo history the studio can hold depends on layer sizes and available memory. See the [development roadmap](docs/development-roadmap.md).

## Verify the studio

Run these commands from the repository root with the console executable from the same Godot archive.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_3.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
```

See the [Pass 3 completion report and desktop captures](docs/pass-3-completion.md), [Pass 2 report](docs/pass-2-completion.md), and [Pass 1 report](docs/pass-1-completion.md).
