# Pixel Art Studio

A standalone desktop studio for drawing pixel art and building original characters from editable shapes. It runs locally in Godot 4 with the Compatibility renderer.

## Launch on Windows

On the development computer, double-click **Launch Pixel Art Studio.cmd** in this folder. The launcher uses the standard Godot 4.5.2 executable already set up in `.tools`.

On another computer, download and extract the **standard** Windows x86-64 build. Place `Godot_v4.5.2-stable_win64.exe` in a `.tools` folder next to the launcher. [Godot 4.5.2 downloads](https://godotengine.org/download/archive/4.5.2-stable/)

From the repository folder on any Windows computer, you can also launch the project from PowerShell.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path .
```

## Create an original character

- Choose **Create an original character** on Welcome. Set the drawing size, choose proportions and a view, then choose **Lay out starting shapes**.
- Select or drag a part, then adjust its size or tilt. **Match the opposite side** mirrors changes where appropriate. Continue through the outline, colors, and light steps.
- Choose **Save editable creation** to save the construction and layers together in a `.pixelbuild` file. Choose **Make a drawing copy** to paint individual pixels, **Make a variation** to keep a separate construction, or **Save finished picture** for a transparent PNG.

## Create artwork from an idea or picture

- Open **Create Artwork** from Welcome or the drawing editor. Describe any subject, or choose **Help me describe it** for a short, optional guide. **More choices** adds a style, viewpoint, lighting, colors, a background, or how you plan to use the picture.
- For a local conversion, choose **Turn a picture into pixel art** and open a PNG or JPEG. Adjust **Pixel detail**, the number of colors, and the drawing size, then preview the result. Your original file stays separate.
- To use the optional online service, open **OpenAI setup**. Create an API key in your developer account, connect it for the session, and set a local monthly allowance. The studio keeps the key in memory for the session. It shows what will be sent and asks before charging can occur. API billing and any available credits are managed in the OpenAI developer account.
- To edit part of a picture, select **Change part of a picture** and drag a rectangle over the original preview. **Protect outside selection** preserves surrounding pixels when you accept the result. Compare the pictures, then choose **Open as new drawing** or **Add as layer**. **History** opens stored results without another request. [OpenAI API keys](https://platform.openai.com/api-keys)

## Use AI offline on Windows

- Open **Create Artwork → Offline AI** and check this computer. Start with **Stable Diffusion 1.5**, the lighter model to run, or choose optional **Stable Diffusion XL** for higher-resolution results on a suitable machine. Review the download size and model license before choosing **Download and install**. **Install from a file** verifies the same publisher packages if you already downloaded them on another computer.
- Choose **Graphics card (Vulkan)** if your driver and graphics memory suit the model. Choose **Computer processor (CPU)** on a PC without a suitable graphics card. Then choose **Make a test picture**. Installation and testing decisions apply to the Windows computer you are using.
- Offline generation stays on the computer and uses no API account or credits. The model creates from descriptions and can use one starting picture for whole-picture changes. Accepted results use the regular editor. The studio keeps the offline and online provider choices separate.
- Copy your `.pixelstudio`, `.pixelbuild`, `.pixelcharacter`, and exported images to move your work to another computer. Model packages, local history, and the OpenAI session key are separate from those files. [Offline AI packages and verification](docs/pass-4b-completion.md)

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

Fashion Studio uses temporary demonstration artwork. The Draw Artwork timeline has selectable sample frames. Future specialized tools are labeled **Coming later** on Welcome.

The engine supports 1 to 4,096 pixels per side. The amount of painted artwork and undo history the studio can hold depends on layer sizes and available memory. See the [development roadmap](docs/development-roadmap.md).

## Verify the studio

Run these commands from the repository root with the console executable from the same Godot archive.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_3.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_4.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_4b.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_3.gd --quit-after 900 -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
```

See the [Pass 4 completion report and desktop captures](docs/pass-4-completion.md), [Pass 3 report](docs/pass-3-completion.md), [Pass 2 report](docs/pass-2-completion.md), and [Pass 1 report](docs/pass-1-completion.md).
