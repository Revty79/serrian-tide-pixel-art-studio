# Pixel Art Studio

A standalone desktop studio for drawing pixel art, creating original characters, and building pictures with reusable artwork. The V1 prototype runs locally in Godot 4 with the Compatibility renderer.

## Launch on Windows

Extract **Pixel Art Studio 1.9.0 - Portable.zip** from the Windows Desktop into a new folder. For a clean first session, double-click **Launch isolated testing.cmd**. The testing browser stays inside its own data folder. Use **File → Artwork and app folders** to find it. **Pixel Art Studio.exe** opens the regular personal profile. Keep the adjacent PCK file in the same folder. The portable build includes the Godot runtime. See the [Windows installation and update guide](docs/windows-install-and-update.md) and the [1.8.4 movement report and visual comparisons](docs/v184-movement-completion.md).

## Follow an AI picture or stop it

Start a request in **Create Artwork** or choose **Offline AI** to test a local model. The bar just under the studio tabs follows the same request while you draw. It shows the stage, provider, elapsed time and measured steps when available. **Cancel** stops a local job. **Stop waiting** explains the possible charge before leaving a remote request. **Show** brings you back to the result. [See the status bar](docs/v183-progress-completion.md)

## Save and open by picture

Use **File → Open saved work** or **Ctrl+O** from any studio. First save and **Save As** use the same thumbnail grid, places, search and preview. Check the full destination below the name. If another file has that name, **Keep both** makes a numbered copy. **Ctrl+S** updates a named file. **Ctrl+Shift+S** lets you choose a different location or name. [Saving and finding artwork](docs/equipment-and-gallery.md#save-by-picture)

## Prepare a character for animation

Choose **Original Character → Animation-ready** for a new layered character. For an existing picture choose **Make this character movable → Guide me through preparation**. Confirm the direction and check the dots. Connect overlapping parts or separate a flat picture. Choose **Test movement → Preview joint overlaps**, try a bend, then keep or reject it. Use **Layers → Correct this boundary** to move a stray piece back. Repair is optional. **Keep & save…** saves the editable setup. [Movement review and limits](docs/v184-movement-completion.md) · [Step-by-step guide](docs/character-preparation.md) · [Offline model tests and licenses](docs/offline-model-review.md)

## Find a picture or dress a character

Choose **Open saved work** to browse pictures in ordinary folders, your library, projects or collections. Select an animation and press **Play**. Choose **By filename…** to enter a name or path in the browser.

Choose **Fit to character → Prepare equipment for reuse** to start with a practice character or your own movable drawing. Compare a proposed outfit with the original, correct the fit and save an independent copy. Capture poses in Anatomy & Pose Studio to try another outfit on the same movement later. Automatic movement needs matching joints and artwork for the chosen view. [Picture guide and fitting steps](docs/equipment-and-gallery.md) · [Editable formats](docs/anatomy-formats.md) · [Separate export layers](docs/artwork-export-formats.md)

## Pose a 3D character or make a drawing movable

Open **Anatomy & Pose Studio** from Welcome or **More studios**. Choose an adult 3D foundation, adjust its appearance, and pose it from different views. Render a local pixel artwork preview and keep it as editable artwork. For an existing picture, choose **Make this character movable** to place joints and connect body-part layers while preserving the original.

In either mode, position the character and choose **Capture Pose as Frame**. Pose again, capture another frame, and choose **Play**. **Save & export** transfers the editable captures to Animation Studio. [Anatomy & Pose Studio guide](docs/anatomy-and-pose-guide.md)

## Learn or plan an artwork project

- **Help me use this screen** explains the current workspace, shows an example, and offers a walkthrough. **Learn and plan → Pixel Art Academy** opens drawing, color, animation, and other lessons. Choose **Practice separately** to try the real tools without changing open artwork.
- **Learn and plan → Guidance settings** controls optional reminders. **Guidance off** leaves requested help, safety messages, and spending approvals available.
- Open a drawing, animation, or Artwork Library project and choose **Creative checklists** to track your own tasks. **Artwork readiness** reviews measurable details before export. A portable library project can carry its project checklist.

## Turn a picture into an animated sprite

Open **Character Production** from Welcome or **More studios** to see an editable character project and its movements by direction. Choose an approved drawing and optional directional drawings. Drag timeline pictures to reorder them, or disable a picture to leave it out of playback and the default export. **Preview finished game artwork** displays the sprite without guides. [Movement templates](docs/movement-templates.md)

In **Animation Studio**, choose **Create an animation with AI**, **Animate existing artwork pieces**, or **Draw animation pictures manually**. A whole AI movement uses the selected provider's GIF preview access. Choose an editable movement plan, specify a view and timing, and review each online request before sending. A returned GIF shows its first picture and actual timing. Play or scrub the returned pictures, choose **Continue to finishing**, or save the original GIF. **History** brings back the GIF and reference locally.

Save the approved character as an editable drawing. **Draw Artwork → Animate** starts a movement from that drawing at its finished size. In **Animation Studio → AI and GIF**, choose the approved drawing and **Create another movement** to add actions or directions to the same animation project. Use **Finish a sprite copy** to clear backgrounds, reduce halos, trim shared space, and align the sprites. **Export → Review movement and export readiness** provides a contact sheet and measured picture, timing, placement, and transparency details.

Choose **Turn a picture into an animated sprite** from Welcome. Use a photo, drawing, or saved reusable artwork. Prepare a copy, name the movement and viewing direction, and separate the layers or marked pixels you want to move. Choose where each part turns or which other part it follows. Try a starter movement, or open the timeline to create your own poses. The timeline is where you edit individual pictures, save the editable animation, or export an animated PNG or sprite sheet.

You can prepare one additional pose at a time in the same AI workspace. Choose whether to insert a full animation picture, replace a picture, or add a layer. Compare it with the prior artwork to line up the pose. A compatible provider can use a picture from the animation as a reference. Choose the description option for a model that creates from words.

In **Create Artwork**, art style and artistic detail guide the appearance. Rendering quality and AI generation dimensions control the provider request. Choose **Finished size** for a small editable sprite and **Actual pixels** to compare how it reads. Local sizing and color changes reuse the received artwork.

Select **Quick start** in the app or read the [beginner guide](docs/beginner-guide.md) and [eight optional exercises](docs/learning-exercises.md). The [V1 release notes](docs/v1-release-notes.md) and [requirements inventory](docs/v1-requirements.md) list supported workflows and limits.

## Run the source project

Double-click **Launch Pixel Art Studio.cmd** to use your regular artwork with the source build. Use **Launch Pixel Art Studio Test Profile.cmd** for isolated source testing. On a new development computer, extract the standard Godot 4.5.2 Windows x86-64 build into `.tools`, including its console executable for the verification commands. [Godot 4.5.2 downloads](https://godotengine.org/download/archive/4.5.2-stable/)

From the repository folder on any Windows computer, you can also launch the project from PowerShell.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64.exe' --path . -- --artwork-home "$(Get-Location)\build\development-profile" --testing-profile
```

## Create an original character

- Choose **Create an original character** on Welcome. Set the drawing size, choose proportions and a view, then choose **Lay out starting shapes**.
- Select or drag a part, then adjust its size or tilt. **Match the opposite side** mirrors changes where appropriate. Continue through the outline, colors, and light steps.
- Choose **Save editable creation** to save the construction and layers together in a `.pixelbuild` file. Choose **Make a drawing copy** to paint individual pixels, **Make a variation** to keep a separate construction, or **Save finished picture** for a transparent PNG.

## Create artwork from an idea or picture

- Open **Manage AI Providers** in Create Artwork to choose a provider and see its current model, features, credentials, and allowance. Existing offline models stay available. Each paid request has its own review. [Provider setup and capability matrix](docs/ai-providers.md)

- Open **Create Artwork** from Welcome or the drawing editor. Describe any subject, or choose **Help me describe it** for a short, optional guide. **More choices** adds a style, viewpoint, lighting, colors, a background, or how you plan to use the picture.
- For a local conversion, choose **Turn a picture into pixel art** and open a PNG or JPEG. Start with **Keep original detail** and **Keep original colors**. Choose a starting style or set the conversion width and height, number of colors, and finished dimensions yourself. Use **More conversion controls** to protect colors, change edges, or add other optional adjustments. Preview and compare both pictures before opening the result. [Picture conversion walkthrough](docs/beginner-guide.md#use-a-picture-a-description-or-an-optional-helper)
- To use OpenAI, choose it in **Manage AI Providers**. Connect your developer key for this session or remember it with Windows protection, and set an OpenAI allowance. The studio shows what will be sent and asks before charging can occur. OpenAI account usage shows the actual charges.
- To edit part of a picture, select **Change part of a picture** and drag a rectangle over the original preview. **Protect outside selection** preserves surrounding pixels when you accept the result. Compare the pictures, then choose **Open as new drawing** or **Add as layer**. **History** opens stored results without another request. [OpenAI API keys](https://platform.openai.com/api-keys)

## Build a picture in layers

1. In **Create Artwork**, choose **Build my picture in layers**. Use the current picture or choose **Plan a blank drawing**. Ask yourself what goes behind everything, what should stand out, and what you may want to adjust separately. Write your own steps or edit the optional starting suggestions.
2. From **Build in layers** in **Draw Artwork**, choose **Create something on a new layer**. Name it and describe the piece. You can work from a description alone or choose which artwork the provider may use. **Change this layer** and **Improve this selected part** start with the piece you choose.
3. Pick the provider in **Create Artwork**. Offline AI accepts one starting picture for a whole-picture change. The studio can still crop and place its result within an exact selection locally. Online requests show their uploads and cost before sending.
4. Choose **Preview placement** when the result is ready. Drag to move the piece and drag its corner or enter dimensions to resize it. Use **Remove background** and click the background color on the original. **Only connected pixels** protects matching colors enclosed inside the subject. Move, crop, or refine the piece before applying it.
5. **Add as a new layer** leaves the previous layers intact. You can instead replace the current layer or its selected pixels with confirmation, or open the result as a separate drawing. If the drawing, layer, or selection changed while a request was running, open the result separately.

## Use AI offline on Windows

- Open **Create Artwork → Offline AI** and check this computer. Start with **Stable Diffusion 1.5**, the lighter model to run, or choose optional **Stable Diffusion XL** for higher-resolution results on a suitable machine. Review the download size and model license before choosing **Download and install**. **Install from a file** verifies the same publisher packages if you already downloaded them on another computer.
- Choose **Graphics card (Vulkan)** if your driver and graphics memory suit the model. Choose **Computer processor (CPU)** on a PC without a suitable graphics card. Then choose **Make a test picture**. Installation and testing decisions apply to the Windows computer you are using.
- Offline generation stays on the computer and uses no API account or credits. The model creates from descriptions and can use one starting picture for whole-picture changes. Accepted results use the regular editor. The studio keeps the offline and online provider choices separate.
- Copy your `.pixelstudio`, `.pixelbuild`, `.pixelcharacter`, and exported images to move your work to another computer. Model packages, local history, and the OpenAI session key are separate from those files. [Offline AI packages and verification](docs/pass-4b-completion.md)

## Dress a character in Fashion Studio

- Open **Fashion Studio** to customize a character with the available hair, outfits, and equipment. The guided suggestions and individual choices are both available.
- Existing `.pixelcharacter` files open in Fashion Studio. Save your selections, make a separate variation or drawing copy, or export a transparent picture.
- **Dress my own character** starts with a body from your reusable artwork. Add your own hair, clothes, and equipment with **Add clothing or gear**. If you marked connection points on both pieces, you can line them up in the placement preview and fine-tune the result. Save your character as editable assembled artwork or keep it in the library.

## Create and reuse your own artwork

1. Draw or import artwork. In **Draw Artwork → Reusable pieces**, choose **Save for reuse**, **Save current layer for reuse**, **Save selected pixels for reuse**, or **Choose layers to save for reuse**. Use Freehand Selection for an irregular shape. If a background is in the way, remove it and clean the edges before saving. For a generated picture, choose **Edit as a reusable piece** in Create Artwork.
2. Give your piece a name. You can organize it with your own categories, collections, and tags. Use **Connections** to click and name places where pieces meet. **Size and fit** keeps optional physical dimensions, viewing direction, and your own fit notes. The preview grid shows pixel size.
3. Open **Reusable artwork** to browse your pieces, search names and tags, or filter by category, collection, favorites, and recent use. Choose **Add to my drawing**, then move or resize the preview and accept it. If both pieces have connection points, choose the two points and press **Connect these points**.
4. Select a layer belonging to a placed piece and use **Placed piece actions** to move, recolor, duplicate, hide, reorder, or remove that copy. Individual layers also work with the usual drawing tools. **Update from the library** previews a newer source revision and asks before replacing the copy.
5. Use **Save as a reusable assembly** to keep the whole arrangement together. **Save portable copy** exports an editable `.pixelpiece` or `.pixelassembly` file. It contains the artwork and its settings, including the placed layers needed to reopen it on another computer.

A connection point helps line up two places in a preview. Fitting details such as garment shape and viewing angle are choices you can make with the manual tools. Extracted pieces contain the pixels you selected. Use an individual AI request if you want to create a new version of artwork that a foreground object hides.

## Animate your artwork

1. Open **Animation Studio** from Welcome, or choose **Animate this drawing** in Draw Artwork. You can also start from Fashion Studio, Reusable artwork, a saved assembly, an image, or a blank animation. The studio keeps a separate editable copy.
2. Name a movement and choose a viewing direction. Use **Pictures** to add, copy, and reorder pictures. Select several with Ctrl or select a range with Shift. Set a duration in **Movement**. Shorter durations play faster. Use **Play**, **Loop**, and **Speed** to review the motion.
3. To animate a wheel, door, arm, or another artwork piece, open **Pieces**, choose where it turns, and save an important pose. Use **Make room for more poses** under Pictures. Set a later pose and choose whether the movement starts or finishes slowly. Use **Follow another piece** to connect a related part.
4. Choose **Draw this picture** for the drawing tools, then **Keep frame edits** to apply your artwork. **Compare** shows nearby pictures and guides. **Make editable pictures** keeps the displayed poses as pixels if you want to correct one pose directly. The animation's AI menu uses the same providers, upload approvals, and placement previews as Create Artwork.
5. **Save** keeps the layers, timing, directions, and poses in a portable `.pixelmotion` file. **Export** saves PNG pictures, sprite sheets with positions and timing, or an animated PNG. **Import a sprite sheet** can read a grid or hand-marked rectangles. **Use timing from a sprite sheet** reads the accompanying `.frames.json` file. [Pass 7 formats and verification](docs/pass-7-completion.md)

## Draw from scratch

- Choose **Draw from scratch** for a transparent drawing or **Open example** to explore the five layers of *Moonrise at Alder Reach*.
- Choose a drawing tool on the left and a color and layer on the right. Drag the panel dividers to adjust the workspace.
- Scroll to look closer, hold **Space** and drag to move around, and use **Fit View** to see the entire drawing. **Grid** shows pixel edges when you look closely.
- **Save** writes an editable `.pixelstudio` file. **Save Finished Image** writes a separate picture of the visible layers and keeps transparent areas. The file chooser initially opens in the studio's local **Artwork** folder.
- **Size & space** previews changes to the drawn pixels, space around them, or a separate finished picture. Scroll to look closer without affecting the drawing.
- **Box Selection** draws a rectangle. **Freehand Selection** traces an outline. **Color Selection** picks a group of touching pixels with the same or similar color. Leave the selection in place to restrict painting or use **Selection** to copy, cut, paste, or move pixels. Clear it when you want to draw anywhere again.
- **Ellipse**, **Polygon**, **Freeform Shape**, and **Curve** create a preview you can turn into pixels with **Apply shape**. Turn on one or both mirror buttons for balanced shapes. Use **Adjust artwork** to reshape a piece, change colors or palettes, add edge lighting and shadows, isolate a subject, or convert selected pixels to pixel art.
- **Layer actions** duplicates, clears, joins, imports, copies, and exports individual layers. The eye toggles visibility. **Visibility** sets how much shows through and **Lock** protects pixels. **Manage drawing reference** places a separate photo or sketch beside or behind the drawing. The reference stays in the editable file and out of the finished image.
- **Learn and plan → Quick start** opens the compact reference for drawing, saving, and exporting.

Fashion Studio keeps a set of temporary demonstration artwork. Open Animation Studio for an editable timeline. The sample strip in Draw Artwork shows an example and provides a shortcut into your own animation.

The engine supports 1 to 4,096 pixels per side. The amount of painted artwork and undo history the studio can hold depends on layer sizes and available memory. See the [development roadmap](docs/development-roadmap.md).

## Pick a creative goal

From **Welcome**, choose a creative goal. The **More studios** menu opens additional workspaces. **Walk me through it** gives one suggested step at a time and opens the tools for that step. You can still start by drawing, importing a picture or using it as a sketch, describing an idea, or using artwork you have already saved.

- **Terrain Studio** repeats your current drawing across, down, or both ways. Red marks show where opposite edges differ. **Move edges into the middle** gives you a layered copy to paint, and **Draw across edges** lets the pencil and eraser wrap. **Match opposite edges** copies strokes along the chosen edges. Compare the repeat again before keeping it as a tile.
- **Tileset Studio** uses one custom tile width and height per collection. Draw a tile, open a reusable piece and keep its drawing, or choose cells from an imported sheet. In **Name and mark edges**, give touching sides the same label. Enable **Find matching tiles** to use those labels and the selected tile's variation tag. When no tile matches, the test leaves the cell alone and explains the missing join. Paint, fill, erase, replace, and place reusable objects on the temporary grid. A saved animation with the same drawing dimensions can play on a tile. **Export tile sheets** keeps the original pixels and writes a companion description.
- **Connected Sections** divides an overview into editable drawings. Edit one or import an independently detailed replacement. Its footprint is the space it takes in the overview. **Choose a neighbor** checks a shared border, and **Draw with neighbor beside** opens the other artwork as a separate reference. Export selected section drawings, transparent pictures, and their positions.
- **Building, Character, Creature, Equipment, Object, and Effects Studios** offer editable plans, comparison, and access to the existing layer, reusable artwork, placement, and animation tools. You can bypass the body-shape tool and draw any character. In Effects Studio, **Paint a glow layer** sets two colors, a center, dimensions, and strength. Adjust its layer or animate it like any other piece.
- **Icon & Interface Studio** compares icons at different display sizes and on light, dark, or clear backgrounds. Keep a frame as a picture, choose **Mark corners and edges**, and set what stays fixed or stretches or repeats. **Try a panel size** previews a new copy. **Export picture and regions** saves the source PNG and its marked regions. **Export at panel size** saves a separate image using the target size.

**Save collection** writes a portable `.pixelcollection` file that contains the artwork, layers, test setup, and optional colors and style notes. **Keep in collection** updates the selected tile, section, or picture after editing it in Draw Artwork. **Save** in Draw Artwork can still write a separate drawing. Shared notes are available across the studios in the same collection. Online requests still ask before uploading or spending, and offline generation uses the model installed on the current computer. [Pass 8 formats, limits, and walkthroughs](docs/pass-8-completion.md)

## Find, organize, and export artwork

Open **Artwork Library** or choose **Find my artwork** from Welcome. Saved artwork appears as a linked file. Use **Add artwork** or **Add a folder of artwork** to find older files, pictures, and animations. You can put the same artwork in several projects and collections. Removing a membership leaves the file in place.

1. Choose **New project** and give it a name. Add collections to organize the work. **Project preferences** can save colors, a cover, references, a viewpoint, and suggested sizes. **Artwork actions** can set a favorite, archive an item, keep a named revision, or make a separate editable copy.
2. Search by name or tags. Use **Filters** for details such as source, artwork type, size, and date added. Select several items and choose **Compare selected** to see them side-by-side.
3. Choose **Export selected** or **File → Prepare artwork for export** in a creation studio. Choose the files, destination, sizes, and profile. Review the names before writing. PNG and lossless WebP preserve clear areas. JPEG uses your chosen background. Godot and Phaser animation profiles include timing and frame metadata. The Atlas-ready profile writes a documented folder for an independent reader. [Export formats and engine examples](docs/artwork-export-formats.md)
4. Use **Move & back up** to save a portable project or confirm a backup. Copy the package to another computer, then select **Import artwork package** or **Restore a backup**. Review the contents and choose a separate library or add independent copies. [Package format and transfer guide](docs/portable-artwork-packages.md)

## Verify detailed character movement

Use Godot 4.5.2, the local [pose reader](docs/anatomy-licenses.md) and Python with Pillow. Run these from the project folder with a fresh test location. Give each desktop script its own artwork home. Their output stays in the ignored build folder. No online account or paid generation is needed.

```powershell
foreach ($size in @('1440x900','980x685')) {
    $run = "$pwd/build/review-$size-$([guid]::NewGuid())"
    $a = "$run/motion"
    $b = "$run/layered"
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v184_movement.gd -- --testing-profile --artwork-home "$a/home" --receipt $a --pose-runtime "$pwd/build/anatomy/Pose recognition"
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v184_art.gd -- --testing-profile --artwork-home "$b/home" --receipt $b --prepared $a --scout "$pwd/assets/character/trail-scout.png"
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v184_connected.gd -- --testing-profile --artwork-home "$run/reopen/home" --receipt "$run/reopen" --prepared $b
    python -B tests/verify_v184.py $a $b
    python -B tools/build_movement_review.py $a $b "$run/viewer"
}
```

Check the exit status and results of each run. Open the generated `viewer/index.html` in a local browser. Compare the shoulders, elbows, wrists and knees at actual size and enlarged. Step through the whole action. Review fit, clothing, identity and foot contact independently. The equipment, file browser, local model, profile upgrade and earlier regression checks still apply.

## Verify creation progress

The first test uses a simulated provider with manually released responses. It checks approval, a delayed reply, the timer, switching studios, percentage display, cancellation, failure, saving and local conversion. The second test requires the previously verified, isolated developer model stores. Run it in the network-disabled Windows verification environment with the release EXE, PCK and `tests/v183_local_progress.gd` staged together under `build/offline-ai-validation`. Keep each store separate from personal data.

```powershell
foreach ($size in @('980x685','1440x900')) {
    $run = "$pwd/build/progress-$size-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $run | Out-Null
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v183_progress.gd -- --testing-profile --artwork-home "$run/home" --receipt $run
    if ($LASTEXITCODE -ne 0) { throw 'Check the progress test log.' }
}

$base = "$pwd/build/offline-ai-validation"
$stage = "$base/verified-progress"
foreach ($task in @('cpu sd15 cpu-store', 'vulkan sd15 store', 'vulkan sdxl store')) {
    $device, $model, $store = $task.Split(' ')
    $tag = "progress-$device-$model-$([guid]::NewGuid())"
    python -B tests/windows_offline_verification.py $tag "$stage/Pixel Art Studio.exe" --headless --path $stage --log-file '@OUTPUT@/app.log' --script "$stage/v183_local_progress.gd" -- --testing-profile --artwork-home '@OUTPUT@/home' --receipt '@OUTPUT@' --model-store "$base/$store" --model $model --backend $device
    if ($LASTEXITCODE -ne 0) { throw 'Check the isolated model log.' }
}
```

## Verify the thumbnail browser

Run the following from the repository root on Windows. Only the restart check reuses a home within its pair. Each run makes its own synthetic files. The test refuses to start in an existing Artwork folder. Check the printed failure count and the exit code.

```powershell
foreach ($size in @('980x685','1440x900')) {
    $run = "$pwd/build/files-$size-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $run | Out-Null
    $engine = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
    $options = @('--path', '.', '--resolution', $size, '--script', 'res://tests/v182_files.gd', '--', '--testing-profile', '--artwork-home', "$run/home", '--receipt', $run)
    & $engine @options
    if ($LASTEXITCODE -ne 0) { throw 'Check the file test log.' }
    & $engine @options --reopen
    if ($LASTEXITCODE -ne 0) { throw 'Check the restart test log.' }
    & $engine --path . --resolution $size --script res://tests/v182_save_as.gd -- --testing-profile --artwork-home "$run/other-studios"
    if ($LASTEXITCODE -ne 0) { throw 'Check the other studios.' }
}
```

## Verify preparation and repair

Use a fresh test folder for each run. The desktop checks use the licensed developer reference and the existing pose runtime described in [Anatomy licenses](docs/anatomy-licenses.md). The online return is simulated. The CPU pose reader is real.

```powershell
foreach ($size in @('980x685','1440x900')) {
    $run = "$pwd/build/prepare-$size-$([guid]::NewGuid())"
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v181_preparation.gd -- --testing-profile --artwork-home "$run/home" --receipt "$run" --pose-runtime "$pwd/build/anatomy/Pose recognition" --reference "$pwd/build/anatomy/licensed-reference.jpg"
    python -B tests/verify_prepared_walk.py $run
}
```

The separate genuine image test requires an already verified developer installation, graphics runtime and sufficient memory. It has no online mode. Use an absolute path to that test store and a new output directory. The independent image checks use Pillow.

```powershell
foreach ($model in @('sd15','sdxl')) {
    $run = "$pwd/build/local-$model-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $run | Out-Null
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/v181_local.gd -- --testing-profile --artwork-home "$run/home" --receipt $run --model-store "$pwd/build/offline-ai-validation/store" --model $model
}
```

## Verify fitting and the visual browser

Use a new test folder for each window. The following commands exercise the windows, write screenshots and check the exported frames with Python and Pillow. To include local posture estimation, add `--reference` with a licensed picture and `--pose-runtime` with the prepared local Pose recognition directory after `--receipt $run`. On the extracted release, use its executable and folder, and supply the absolute path to the test script. The test runs separately from personal artwork.

```powershell
foreach ($size in @("980x685", "1440x900")) {
    $run = Join-Path $PWD ("build/fit-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $run | Out-Null
    & '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution $size --script res://tests/v18_fitting.gd -- --testing-profile --artwork-home "$run/home" --receipt $run
    if ($LASTEXITCODE) { throw "Studio test failed" }
    python -B tests/verify_equipment.py "$run/aligned"
    if ($LASTEXITCODE) { throw "Layer comparison failed" }
}
```

For older character alignment and directional save conflicts, run the same command with `res://tests/v18_alignment.gd` and a fresh receipt folder. For additional format coverage, use `res://tests/v18_gallery_formats.gd` with `--samples` pointing to a synthetic folder containing each type named at the top of the script. Include a multi-frame GIF and a PNG sheet with matching `.frames.json`. The [release report](docs/v18-fitting-completion.md) lists the fixtures used.

## Verify the studio

Use a separate artwork home and log for each command. The testing launcher above is for owner testing. For development pass --testing-profile and --artwork-home with a new absolute directory after the Godot argument separator. The V1.9 checks require a complete assertion summary and a normal process exit. The two older windowed frame cutoffs were removed so that a busy computer must finish the assertions. See the [V1.9 reliability report](docs/v190-reliability.md) for the stress matrix and additional checks.

Run these commands from the repository root with the console executable from the same Godot archive.

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_3.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_4.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_4b.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_5.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_6.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_7.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_8.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_9.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_3.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_4.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_5.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_5.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_6.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_6.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_7.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_7.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_8.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_8.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/pass_9.gd -- --desktop --large
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_9.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_10.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/pass_10.gd -- --desktop
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_picture_conversion.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_learning_and_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v2_learning_and_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/v2_learning_and_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_animation_workflows.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v2_animation_workflows.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/v2_animation_workflows.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_game_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v2_game_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/v2_game_sprites.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_character_production.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v2_character_continuity.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v2_character_continuity.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 980x685 --script res://tests/v2_character_continuity.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/v17_anatomy.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --path . --resolution 1440x900 --script res://tests/v17_anatomy.gd
python -B tests/v15_index_cleanup.py
```

See the [Pass 9 completion report and desktop captures](docs/pass-9-completion.md), [Pass 8 report](docs/pass-8-completion.md), [Pass 7 report](docs/pass-7-completion.md), [Pass 6 report](docs/pass-6-completion.md), [Pass 5 report](docs/pass-5-completion.md), [Pass 4 report](docs/pass-4-completion.md), [Pass 3 report](docs/pass-3-completion.md), [Pass 2 report](docs/pass-2-completion.md), and [Pass 1 report](docs/pass-1-completion.md).
