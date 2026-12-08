# V2 refinement 1 · Picture-to-pixel-art conversion

Pixel Art Studio 1.1.0 removes the silent conversion-detail reduction and lets imported images start with their decoded pixels intact. The change applies to local PNG and JPEG conversion, including artwork selected in the drawing editor. The original file stays protected through the editor, history, layers, reusable components, and variations.

## Use the converter

1. Open **Turn a picture into pixel art** and choose a PNG or JPEG. To keep all detail and colors, leave **Preserve original** selected and keep the finished size unchanged.
2. For a stylized result, pick **Subtle pixel art**, **Detailed pixel art**, or **Classic pixel art**, then adjust the settings. **Keep original detail** uses the source width and height. Uncheck it to set the sides independently or link their proportions.
3. Choose a color count or a custom palette. Under **More conversion controls**, pick a color from the original, reserve greens or warm shades, or mark a region that should retain its colors. Use smooth reduction for blended edges or nearest pixel for existing pixel art. Fine-mark protection, texture, light, outlines, dithering, background, and speck cleanup are optional.
4. **Preview local conversion** computes the exact finished picture. Check the original dimensions, detail, finished dimensions and color count. Use **100%**, synchronized pan and zoom, **Inspect area**, or **Show original in result**. If the preview is fitted from a reduced display texture, zoom into the actual pixels.
5. Open a new drawing, add a layer, or choose **More actions** for a reusable piece or variation. Rerun the preview after a settings change. **Show AI reinterpretation tools** opens the separate optional workflow for making a new artistic interpretation.

Keeping every pixel preserves the original style. The starting styles are editable recipes. A lower detail setting keeps fewer working pixels even if the finished image is larger. When proportions differ, the selected fit mode pads, crops, or explicitly stretches. Color counts are visible distinct RGB colors, excluding fully transparent pixels. A protected region can add colors beyond the palette limit. A picked color can occupy an exact palette slot, and an incompatible custom palette or color limit is reported before applying it.

## What changed

V1 fit the source into a grid with a 512-pixel maximum side, rounded the RGB values to 32 levels per channel, and reserved its limited palette for the most frequent bins. Upscaling back to the finished size could approximate the discarded pixels. The previous adjustment preview used a separate longest-side limit and a similar frequency-based palette.

The shared conversion code processes independent detail and output dimensions up to 4,096 per side. For reduced color counts, it builds a bounded histogram, splits clusters on the perceptual axis with the greatest weighted variance, and finds a weighted median for each split. Sublinear population weighting gives small accents room next to dominant colors. The automatic palettes have optional explicit swatches, hue-family coverage, and a cached Oklab-based assignment. Frequency-only selection, histogram-based median cut, and perceptual clustering were considered. This deterministic variant performed well on the tested map and small accents while keeping its working data bounded. Color quantization leaves the alpha bytes alone, and smooth scaling uses premultiplied colors around clear edges. [Quantization survey](https://faculty.uca.edu/ecelebi/documents/AIRE_2023.pdf) · [Oklab](https://bottosson.github.io/posts/oklab/)

Conversion work runs in a worker. Native image operations and palette stages report progress, and cancellation stops at a safe checkpoint. Preview display uses limited fitted textures and crops from the actual images when zoomed in. Allow for the current source, working detail, output, display and history storage when processing large pictures.

## Matched comparisons

The owner’s exact picture was unavailable for this test. A public-domain Natural Earth map was prepared at the same 793 × 426 dimensions. The three color-reduced comparisons below used a 64-color cap. The first V2 comparison used the same 512 × 275 working detail and nearest sampling as V1. The full-detail comparison used all 793 × 426 pixels. Coverage measures the green and warm families using hue and saturation thresholds on the same every-other-pixel sample. The color error is the mean absolute per-channel difference in 8-bit RGB. These measurements describe the fixtures and do not grade artistic style.

| Map result | Working detail | Green or warm samples retaining their family | Mean absolute RGB channel error |
|---|---:|---:|---:|
| V1, 64 colors | 512 × 275 | 8,504 of 9,420 | 3.92 |
| V2, 64 colors, matched detail | 512 × 275 | 8,826 of 9,420 | 3.26 |
| V2, 64 colors, full detail | 793 × 426 | 9,420 of 9,420 | 2.24 |
| V2, preserve original | 793 × 426 | 9,420 of 9,420 | 0.00 |

The comparison map retained some green and brown in V1, so it did not reproduce the owner’s exact gray-land appearance. At matching display size, the V2 full-detail map kept more shoreline, mountain shading, and desert color than the V1 preview. A controlled blue-heavy illustration better isolated the palette problem. V1 represented none of its four small green, brown, gold, and red patches within the same RGB-error threshold. V2 represented all four at 32 colors. [Map original, V1, and V2](screenshots/v2-conversion/01-world-map-comparison.jpg) · [Small accents original, V1, and V2](screenshots/v2-conversion/02-small-color-regions.jpg) · [Natural Earth data and public-domain terms](https://www.naturalearthdata.com/about/terms-of-use/)

On the 1,152-square gold study, reducing to 360 square and then enlarging to the original size used 32 output colors. Fine-mark protection increased visibly bright gold pixels from 27,855 to 151,525 at maximum strength using the same threshold. The circles read more clearly, with thicker and more stepped marks in places. The fantasy character preserved more distinct cloth and small brass details in the V2 preview, with texture simplified at 341 × 512 working detail. [Gold original, smooth, and edge protection](screenshots/v2-conversion/03-golden-lines.jpg) · [Character original, V1, and V2 at matched detail](screenshots/v2-conversion/04-fantasy-character.jpg)

## Fixtures and reproduction

The test source set included a detailed world map, decorative gold fine-line drawing, detailed fantasy character, a natural-color Yellowstone JPEG, the studio’s transparent trail scout sprite, a small pixel-art sample, a blue-heavy illustration with small color features, and a densely painted 4,096-square map crop. The asset downloads, generative fixture, and dense test results are in ignored `build/v2-conversion-fixtures` and sibling run folders. The screenshots in this report are selected verification evidence.

- **World raster** uses Natural Earth II with Shaded Relief and Water. The 793 × 426 frame is prepared by proportionally fitting the world into those dimensions. The dense fixture is a central 4,096-square crop of the same high-resolution raster. [Natural Earth download description](https://www.naturalearthdata.com/downloads/50m-natural-earth-2/50m-natural-earth-ii-with-shaded-relief-and-water/)
- **Grand Prismatic Spring** is a USGS public-domain photo. A proportional reduction prepares a readable 1,800 × 1,213 JPEG for testing. [USGS source](https://www.usgs.gov/media/images/grand-prismatic-spring-0)
- **Fantasy cartographer** was generated with the built-in imagegen tool as an original non-pixel-art test illustration. The chosen source is `build/v2-conversion-fixtures/fantasy-cartographer.png`. The prompt was “Create one original high-detail fantasy character illustration to be used as a pixel-art converter test source. A full-length cartographer in verdigris green, weathered russet wool and aged brass hardware, with a burnt gold astrolabe, standing against a simple blue-gray background. Storybook game concept art, hand-painted textures, fine facial features, patterned seams, readable small colored objects, thin lines, subtle shading and distinct silhouette. Tall portrait composition with the entire character visible. No text, no branding, no UI. Continuous tone illustration, not pixel art.”

```powershell
$g = Resolve-Path '.tools/Godot_v4.5.2-stable_win64_console.exe'
$fixtures = Resolve-Path 'build/v2-conversion-fixtures'
# Optional preparation after obtaining the image sources listed above
python tests/prepare_conversion_fixtures.py $fixtures
& $g --headless --path . --script res://tests/v2_picture_conversion.gd -- --samples $fixtures
& $g --path . --resolution 980x685 --script res://tests/v2_picture_conversion.gd -- --desktop --samples $fixtures
& $g --path . --resolution 1440x900 --script res://tests/v2_picture_conversion.gd -- --desktop --samples $fixtures
foreach ($suite in @('1','2','3','4','4b','5','6','7','8','9','10')) {
    & $g --headless --path . --script "res://tests/pass_$suite.gd"
    if ($LASTEXITCODE) { throw "Pass $suite failed" }
}
& ./tools/build_windows.ps1
```

The core conversion suite also runs without `--samples`. The optional fixture preparation uses Pillow. The app and the conversion engine use Godot and need no Python installation.

## Windows verification and measurements

Godot 4.5.2 Compatibility was tested on Windows x64 with an AMD Ryzen 5 5600G, Radeon RX 6600, and 31.4 GiB of RAM. The final full-size headless run passed **73 checks**. The compact desktop run passed 73 after adding checks for layer placement and source preservation. The earlier 1,440 × 900 desktop run passed its 70 checks, including zoom, history, cancellation and stale-preview handling. All eleven V1 headless suites passed **1,142 checks** with their photo fixture. Passes 4, 5, 6, and 10 were also repeated during integration. [Desktop map comparison](screenshots/v2-conversion/05-desktop-comparison.jpg) · [Advanced controls](screenshots/v2-conversion/06-advanced-controls.jpg)

| Source and conversion | Working detail | Finished size | Visible result colors | Time |
|---|---:|---:|---:|---:|
| World map, preserve original | 793 × 426 | 793 × 426 | Over 4,096 | 0.01 s |
| World map, matched V1 detail | 512 × 275 | 793 × 426 | 64 | 0.22 s |
| World map, full detail | 793 × 426 | 793 × 426 | 64 | 0.41 s |
| Illustrated cartographer, matched detail | 341 × 512 | 1,024 × 1,536 | 64 | 0.48 s |
| Gold linework, smooth reduction | 360 × 360 | 1,152 × 1,152 | 32 | 0.33 s |
| Gold linework, strongest edge protection | 360 × 360 | 1,152 × 1,152 | 32 | 0.64 s |
| Yellowstone photograph | 1,250 × 948 | 1,800 × 1,213 | 128 | 1.44 s |
| Dense cropped terrain, full detail | 4,096 × 4,096 | 4,096 × 4,096 | 64 | 15.21 s |
| Dense cropped terrain, preserve original | 4,096 × 4,096 | 4,096 × 4,096 | Over 4,096 | 0.08 s |

The final measured run peaked at **262.6 MiB** of Godot-tracked allocations and **307.2 MiB** of Windows working set. The compact desktop suite peaked at 270.8 MiB of Godot-tracked allocations. Timings measure the converter after decoding. Loading, displaying, and storing the result add their own work. Dense images can take longer with higher palette limits, optional effects, and less memory or processing power.

The V1 automated online flow continued to pass with labeled simulated responses and no billable calls. The existing offline SD 1.5 Vulkan app-provider test generated a genuine 512 × 512 image in 14.83 s and passed all 21 checks. This refinement did not require any changes to model installation or offline support claims.

## Verified Windows package

- Local distributable `D:\serrian-tide-pixel-art-studio\build\release\Pixel Art Studio 1.1.0 Windows x64 3e0f58d6bc.zip`
- ZIP SHA-256 `bc5763a23366669c6dc1824a7131f0f16d7a6620fb45e8332a1efd0e76f71dfa`
- Size **35,656,974 bytes**. Contents are the executable, adjacent PCK, Windows instructions, and the Godot license and notices. Windows reports product version **1.1.0.0**.

The extracted release executable passed 16 checks in the compact Windows window. It loaded the actual production welcome scene, imported the map, retained original decoded pixels, and produced a separate 64-color result at full 793 × 426 detail. It blocked the outdated preview, then opened the new result in the editor, saved and reopened it, and exported the same pixels as PNG. The original file’s SHA-256 matched after the workflow. The live Windows capture helper returned blank captures for both V1 and 1.1.0 on this run. The external Godot test driver used the actual installed executable and captured frames from its renderer. The driver and source images are outside the ZIP. [Packaged full-resolution conversion](screenshots/v2-conversion/07-packaged-64-colors.jpg) · [Packaged editable result](screenshots/v2-conversion/08-packaged-editable.jpg)

```powershell
$exe = 'D:\path\to\extracted\Pixel Art Studio.exe'
$driver = (Resolve-Path 'tests/v2_windows_package.gd').Path
$picture = (Resolve-Path 'build/v2-conversion-fixtures/world-793x426.png').Path
$qa = Join-Path $PWD 'build/v2-package-smoke'
New-Item -ItemType Directory -Force -Path $qa | Out-Null
$args = '--script "' + $driver + '" --resolution 980x685 --log-file "' + $qa +
  '\verification.log" -- --artwork-home "' + $qa + '" --picture "' + $picture + '"'
Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe) -ArgumentList $args -Wait
```

Extract the release ZIP and double-click **Pixel Art Studio.exe** for normal use. Keep its PCK in the same folder. The local verification receipt beside the ZIP contains the exact published GitHub `main` commit. [Install and update instructions](windows-install-and-update.md)

## Scope and limits

- The 1.1.0 portable package uses the existing Windows export process and datadir. Source filenames, editable formats, libraries, models and user data remain compatible.
- The custom automatic palette accepts 2–1,024 colors. The preview measures distinct visible RGB values through 4,096 and displays a lower bound for larger counts. Extremely rare colors can escape the sampled histogram on very large images. Picking them directly or marking a region keeps them available.
- When deliberately lowering detail, small features can still move, soften, disappear, or become stepped. Compare both pictures and use the edge control before keeping a conversion. JPEG preservation refers to decoded pixels, and the optional local conversion remains conventional image processing.
- Visual comparisons use public and original fixtures. The issue with the owner’s exact map remains available for direct confirmation on their copy, and another physical Windows computer and independent usability testing were outside this run.
