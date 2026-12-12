# Artwork export formats

The [beginner guide](beginner-guide.md) walks through saving your editable work and exporting a finished copy. See the [V1 release notes](v1-release-notes.md) for actual limits and [Windows install and update](windows-install-and-update.md) for moving your work and backing it up. PNG and JPEG also open directly in Draw Artwork for editing. Local conversion previews are available in Create Artwork.

Choose **Artwork Library → Export selected** or open **File → Prepare artwork for export** in the drawing, character, animation, and specialized studios. Select a group or individual items. Review the proposed output names before saving. File names may use `{name}`, `{index}`, `{type}`, or `{project}`. The export subfolder may use `{project}`. **Keep both** adds a numbered ending to a conflicting group. **Skip** keeps the group already present. **Review which files to replace** lists existing destinations for confirmation. Known source, revision, and companion files are protected in every mode.

## Pictures, layers, and animation

| Choice | Files and behavior |
| --- | --- |
| Finished PNG | Exact RGBA pixels at the selected dimensions. Nearest-neighbor resizing preserves hard pixel edges. |
| JPEG | Fills clear areas with your color and supports 1–100 quality. Small changes in color are part of JPEG compression. |
| WebP | Choose lossless for original colors and transparency, or select quality for smaller files. |
| Separate layers | Transparent PNG per layer, including hidden layers. The companion records names, visibility and opacity separately. |
| Editable artwork | Copies the original editable file and its revision metadata. |
| Individual animation pictures | Transparent PNGs and `.frames.json` with movement, direction, frame number, origin, baseline, and milliseconds. |
| Sprite sheets | Transparent PNG pages with the chosen padding, spacing, columns and rows. The companion records actual page sizes and clipping rectangles. |
| Animated PNG | Preserves full color, gradual transparency, loop settings, and frame timing. Exports movements separately. |

An optional finished-image companion lists actual output sizes, file bytes, and whether the chosen settings preserve alpha. Enter up to six explicit sizes for still pictures. Animation uses the first size. Tiles and sections keep their own pixel dimensions. GIF and animated WebP would need a separately verified encoder. The existing animated output is APNG. [Godot Image encoding API](https://docs.godotengine.org/en/4.5/classes/class_image.html)

**Character Production → Export selected** writes the chosen movements as animated PNGs, individual pictures, or sprite sheets. Disabled pictures are excluded unless you choose to include them. The `character-movements.json` companion records each movement's viewing direction, picture order, timings, and enabled count, along with the shared dimensions, origin, and ground row.

Artwork Library's frame, website APNG, Godot, Phaser, and Atlas-ready exports use the same default picture selection. Including disabled pictures keeps their original positions and marks them in the companion file. Playback defaults to the setting saved with each movement. APNG and Phaser can represent a finite play count. Godot's SpriteFrames exposes a loop switch, and the provided importer also returns the finite count in the movement metadata for game code to apply.

## Godot

The Godot profile writes PNG sheets, the generic version 1 timing companion, and `pixel-studio-import.gd`. Copy them together into your project. Add an AnimatedSprite2D and call the reader with the path to the companion. Use the returned `frames` as its SpriteFrames resource and a returned movement's `key` with `play()`. Origin and baseline remain in the returned metadata, where your project can apply them. Use nearest texture filtering for crisp pixels. The reader accepts up to 64 pages with a 256 MiB decoded texture allowance. Tile connections and interface regions use the generic companions described below. [Godot SpriteFrames](https://docs.godotengine.org/en/4.5/classes/class_spriteframes.html) · [Godot AtlasTexture](https://docs.godotengine.org/en/4.5/classes/class_atlastexture.html)

```gdscript
var reader = load("res://art/pixel-studio-import.gd")
var result: Dictionary = reader.sprite_frames("res://art/keeper.frames.json")
if not result.has("error"):
    $AnimatedSprite2D.sprite_frames = result.frames
    $AnimatedSprite2D.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    $AnimatedSprite2D.play(result.movements[0].key)
```

## Phaser

The Phaser profile writes PNG pages, JSON Hash texture atlases and a `.phaser-animations.json` descriptor. Read its `atlases` entries and call `this.load.atlas(entry.key, entry.image, entry.data)` in `preload` using paths relative to your game. Once loaded, `this.anims.fromJSON(data)` creates the named movements. Each frame has a 20 ms base at 50 frames per second plus the authored remainder in the frame's duration field. The atlas records normalized origin coordinates. The generic timing companion retains the original pixel origin, direction names, and baseline. Load tile PNGs and companion information using your game's own tile settings. The local example test runs the Phaser 3.90 loader and animation manager. [Phaser texture atlas loader](https://docs.phaser.io/api-documentation/class/loader-loaderplugin#atlas) · [Phaser animation frame data](https://docs.phaser.io/api-documentation/typedef/types-animations#jsonanimationframe)

## Website artwork

The Website profile offers PNG, JPEG, WebP, APNG, and optional CSS examples. Pick finished image dimensions and inspect the resulting file sizes. Apply a `texture-…` CSS class for repeated textures. Apply a `panel-…` class for a sliced border, keeping the PNG beside the CSS. A common edge and center mode includes the center in the CSS example. For independent repeat and stretch regions, use the region companion or the separately rendered panel at the dimensions you need. [MDN border-image](https://developer.mozilla.org/en-US/docs/Web/CSS/Reference/Properties/border-image)

## Atlas-ready interchange folder

The Atlas-ready profile produces a folder with a version 1 `atlas-manifest.json` whose `format` is `pixel-art-studio-atlas-interchange`. Each entry includes its catalog identity, name, artwork type, dimensions where available, origin, physical scale notes where recorded, tags, description, and relative paths to the emitted files. Keep the manifest and files together. This is an independently readable interchange format for future integration.

- Tile sheets use the existing `.tiles.json` format. The companion specifies the sheet name and size, tile dimensions, each tile rectangle, and the four connection labels in top, right, bottom, left order. Animated tiles have separate APNGs and original millisecond timings in the root manifest.
- Sections use `.sections.json`. It records each logical footprint, section position, editable drawing file, PNG file, and original drawing dimensions. A detailed regional image can use more pixels than its footprint. Touching pairs, uncovered area, and overlap counts are retained.
- Objects, buildings, map icons, and overview pictures may be standalone sources or entries in a specialized collection. Optional `.regions.json` files record corner thicknesses and repeat or stretch choices for interface artwork.

The independent validation command checks PNG sizes, tile rectangles, shared section relationships, image footprints, and animated tile timings.

```powershell
python tests/verify_artwork_package.py atlas '<export folder>/atlas-manifest.json'
```

The shared section, tile, and region companion formats are documented in the previous milestone. [Pass 8 file formats](pass-8-completion.md)

## Aligned character and equipment export, version 1

Choose **Fit to character → Export character and equipment…** on a supported posed drawing or captured movement. Choose a parent directory. The application creates a new folder and writes `equipment.json` last. Treat a folder without a complete companion and all listed images as incomplete. Retry in a fresh location. This is a generic exchange format for finished artwork. Keep the editable movement and movable drawing for later changes.

| Field | Meaning |
| --- | --- |
| `format`, `version` | `pixel-studio-equipment`, integer 1 |
| `family`, `movement`, `direction` | The fitting family and the selected movement and view. A posed still uses one frame. |
| `canvas`, `origin`, `ground` | Frame width and height, an origin pair measured from the frame's upper left, and the ground row. Pixels increase right and down. Use these same values for every layer. |
| `loop`, `plays` | Authored loop choice and total plays. Zero plays means repeat continuously. |
| `parts` | Sheet stems `base`, `combined`, then `piece-01` and so on for each visible piece. The base keeps the body under the clothing. |
| `equipment[]` | Each entry has `layer` (sheet stem), `name`, `category`, `region`, `joint`, `point` (joint in the resting drawing), `side` and `method`. Per-frame placement is already in the pixels. |
| `frames[]` | Enabled pictures in playback order. `index` is the zero-based exported picture, `source_index` is the editable timeline index, `x` and `y` locate its upper left on every sheet, `ms` is its duration, and `order` lists layer stems from back to front. |

For each stem, read `<stem>.png` at the frame rectangle or load the matching full-size frame, such as `piece-01-000.png`. Start on a transparent canvas. Composite the stems in that frame's `order` using ordinary source-over alpha at (0, 0). Compare the resulting RGBA pixels with `combined`. Never paint the combined frame on top. The [independent Pillow reader](../tests/verify_equipment.py) checks frame and sheet agreement and this composition.

One item occupies one render layer. Give a wraparound garment separate back and front pieces. The exporter refuses an interrupted base stack, a missing piece, a piece spread across multiple layers or a combination that fails its own byte comparison. Use the ordinary combined animation export for those cases. Different renderers can round translucent colors differently. Test the actual consumer before relying on interchangeability.

Each sheet must fit 4,096 × 4,096. The frame area multiplied by the enabled count cannot exceed 16,777,216 pixels. That product times the number of visible pieces plus three must fit 64,000,000 pixels. Available memory can impose a lower limit. Use shorter movements or smaller copies when needed.
