# Pixel Art Studio

A standalone, local desktop prototype for drawing pixel art and trying modular character customization. It runs in Godot 4 with the Compatibility renderer.

## Launch on Windows

On the development computer, double-click **Launch Pixel Art Studio.cmd** in this folder. The launcher uses the standard Godot 4.5.2 executable already set up in `.tools`.

On another computer, download and extract the **standard** Windows x86-64 build. Place `Godot_v4.5.2-stable_win64.exe` in a `.tools` folder next to the launcher. [Godot 4.5.2 downloads](https://godotengine.org/download/archive/4.5.2-stable/)

You can also point Godot directly at the project from PowerShell.

```powershell
Set-Location 'D:\serrian-tide-pixel-art-studio'
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path .
```

## Start drawing

- Choose **Create new artwork** for a transparent canvas or **Open example** to explore the five layers of *Moonrise at Alder Reach*.
- Choose a drawing tool on the left and a color and layer on the right. Drag the panel dividers to adjust the workspace.
- Scroll to zoom, hold **Space** and drag to pan, and use **Fit** to center the canvas. **Grid** shows pixel edges at drawing magnifications.
- **Save** writes an editable `.pixelstudio` file. **Export PNG** writes a separate image of the visible layers and keeps transparent areas. On a fresh launch, the file chooser opens in the studio's local **Artwork** folder.
- **Quick start** opens the optional guide from any workspace.

The Character Builder is a session-only demonstration with temporary parts. Its preview changes as you choose colors, hairstyles, clothing, armor, and weapons. The Draw Artwork timeline presents selectable sample frames. The other eight workspaces explain their future roles.

## Verify Pass 1

Run these commands from the repository root with the console executable from the same Godot archive.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
```

See the [completion report](docs/pass-1-completion.md) and desktop captures of [Welcome](docs/screenshots/welcome.jpg), [Draw Artwork](docs/screenshots/draw-artwork.jpg), and [Character Builder](docs/screenshots/character-builder.jpg).
