# Pixel Art Studio

A standalone desktop studio for drawing pixel art and building characters from pictured choices. It runs locally in Godot 4 with the Compatibility renderer.

## Launch on Windows

On the development computer, double-click **Launch Pixel Art Studio.cmd** in this folder. The launcher uses the standard Godot 4.5.2 executable already set up in `.tools`.

On another computer, download and extract the **standard** Windows x86-64 build. Place `Godot_v4.5.2-stable_win64.exe` in a `.tools` folder next to the launcher. [Godot 4.5.2 downloads](https://godotengine.org/download/archive/4.5.2-stable/)

You can also point Godot directly at the project from PowerShell.

```powershell
Set-Location 'D:\serrian-tide-pixel-art-studio'
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path .
```

## Create a character

- Choose **Create a character** on Welcome. Start with what you want the character to do. The guide asks one question at a time and explains what makes the suggested hair, clothing, and equipment fit that role.
- Open a detail such as **Choose a fabric color** and select **Continue the guide** when you are ready. **Show all choices** opens every control on the current page for direct editing. Use **Back** or a step tab to revisit an earlier choice.
- On **Finish**, choose **Save editable character** to keep your choices in a `.pixelcharacter` file. Reopen it from **Open character**, **Open saved work**, or **Recently opened**.
- Choose **Save finished image** for a transparent PNG. Choose **Duplicate character** to make an independent variation, or **Make a drawing copy** to edit the character's individual pixels and layers. The original stays available in Character Builder.

## Draw from scratch

- Choose **Draw from scratch** for a transparent drawing or **Open example** to explore the five layers of *Moonrise at Alder Reach*.
- Choose a drawing tool on the left and a color and layer on the right. Drag the panel dividers to adjust the workspace.
- Scroll to look closer, hold **Space** and drag to move around, and use **Fit View** to see the entire drawing. **Grid** shows pixel edges when you look closely.
- **Save** writes an editable `.pixelstudio` file. **Save Finished Image** writes a separate picture of the visible layers and keeps transparent areas. The file chooser initially opens in the studio's local **Artwork** folder.
- **Quick start** opens the optional guide. Turn off **Show extra guidance** there to hide the extra explanations in both working spaces.

Character Builder uses temporary artwork. The Draw Artwork timeline has selectable sample frames, and the other eight workspaces explain their future roles. The **Create with AI** welcome entry is labeled as a future feature.

The current engine accepts each canvas side from 1 to 1,024 pixels. The 4,096 × 4,096 target and the separate drawing, workspace, and finished-image size controls are covered in the [development roadmap](docs/development-roadmap.md).

## Verify the studio

Run these commands from the repository root with the console executable from the same Godot archive.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
```

See the [Pass 2 completion report](docs/pass-2-completion.md), [Pass 1 report](docs/pass-1-completion.md), and desktop captures of [Welcome](docs/screenshots/pass-2/welcome.jpg), [starting the character guide](docs/screenshots/pass-2/guide-start.jpg), [appearance guidance](docs/screenshots/pass-2/guide-appearance.jpg), and [equipment guidance](docs/screenshots/pass-2/guide-equipment.jpg).
