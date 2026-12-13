# Anatomy project and pose formats

## Editable 3D character

`.pixelanatomy` is a UTF-8 JSON object with `kind: "character"`, `version: 1`, and `asset_revision: 1`. It stores the adult foundation, morph values, surface colors, outfitting, independent left and right gear, bone rotations in degrees, and camera and rendering choices. The current and named movement plans store key poses at normalized times, duration, direction count, loop state, and any frame-time overrides. A matching copy of the program supplies the CC0 character assets. A portable character file contains no detector, reference picture, account details, or profile settings. The session's adult study access is requested again after reopening.

## Movable drawing

`.pixelrig` begins with eight ASCII bytes `PIXRIG1\n`, a little-endian 32-bit JSON length, and the UTF-8 JSON header. The header contains version 1, the ordered stable IDs of the separated layers, and the joint layout, drawing view, layer links, draw order, bend method, filtering, and pose. Two independent editable `.pixelstudio` payloads follow. Each is preceded by its little-endian 64-bit length. The first payload is the preserved source with its original layers. The second holds the working layers. Each payload uses the existing drawing validation and size rules. The load path checks the lengths and rejects unmatched layer IDs and cyclic joint connections. The format remains within the existing library package cap when included in an Artwork Library backup.

V1.8.1 retains the signature and payloads. Optional `starter` and `customized` record the applied template and changes. `view_confirmed` distinguishes a suggested direction from an approved one. Existing drawings without that flag keep their recorded view. `parts_revision` distinguishes accepted pixel changes for movement setup comparisons. Repair layers have their own IDs, pixels and bindings in the working payload. Hidden pieces and approved copies are ordinary independent layers. The preserved source stays separate. Draft selections, recognition marks, temporary bends, requests and local model settings are excluded. Older builds can omit newer optional metadata when saving again.

V1.8.4 retains both payloads and adds `deform = 3` for rounded overlaps. Optional `coverage` entries map a limb joint to the bound working layer ID (`part`), a pixel radius from 0 through 128 and flexibility from 0 through 100. Pose-time extensions stay out of the resting pixels. Reading checks references and bounds. Saving refuses a state that would lose bindings on reload. If reading drops unmatched connections, the opened copy warns and protects the original path. Use 1.8.4 to preserve the new settings when editing.

`.pixelskeleton` contains version 1 and ordered joint records. Points are normalized to the drawing's width and height so a template can be placed on a separate drawing. Applying it gives that copy its own joint layout and layer assignments.

## Reusable poses and editable animation

`.pixelpose` contains a JSON record with version 1. 3D poses carry allowed bone angles separate from body proportions. 2D poses contain planar angles, their drawing view and a skeleton signature. Matching a 3D pose to 2D projects a subset of turns into the selected view and requires visual review. Cross-view 2D transfer requires a new compatible drawing or manual corrections.

The existing `.pixelmotion` format stores rendered frames, layers and timing independently. For 3D, capture in-betweens use the poses retained in the current capture session. For 2D, see the optional saved joints below. Once a movement is saved as `.pixelmotion`, earlier rendered pixels are independently editable. A separately saved 3D movement plan can be rendered again without replacing existing timeline art.

## V1.8 equipment and movement copies

A prepared piece or outfit is a UTF-8 `.pixelfit` document. Its JSON object has `kind` equal to `equipment`, `version` 1 and an ordered, nonempty `items` array. Save to a fresh name. Each item owns its pixels, so replacing a library file cannot silently redress a character. A saved outfit may be opened, edited and saved under another name.

- `id` identifies the independent piece. `name`, `category`, `family` and `region` are descriptions. `joint` and optional `bend` identify the anchor and the bending child. `side` uses 0 for either, 1 for left and 2 for right. `mode` uses 0 for rigid, 1 for fitted, 2 for flexible and 3 for loose. `visible`, `order` and `tint` control appearance.
- `views` maps each supplied direction to its own cropped PNG encoded as base64, pixel `size` and `pivot` percentages across and down the crop. The source file stays untouched. The description of a covered region does not remove underlying pixels.
- `adjust` holds pixel offsets, rotation in degrees, width and height percentages, shape limit, smoothing and original-size choice. `rules` associate adjustments with family, character identity, view and minimum and maximum visible body height. Up to 32 corrections per piece are retained. Adding another retires the oldest. Save a variation to keep different attachment, layer or tint choices.
- The file limit is 1,900,000 bytes. Each item can have 16 views. A crop must fit the drawing limits and contain at most 4,194,304 pixels. All crops together may contain at most 16,777,216 pixels. A dressed drawing must stay within 32 layers including the body. Large outfits may need separate files or smaller copies.

The version 1 `.pixelrig` header can also hold `fit_id`, `profile` and an independent `equipment` array. The profile records family, scale, build, height, ground and origin. View, joints, layer links and poses use the existing movable drawing data. The header limit is 2 MiB including equipment. The source and working drawings remain separate. Human, Fantasy humanoid, Quadruped, Winged and Custom use the existing skeleton starters. The artist chooses joint names and equipment categories.

In a supported `.pixelmotion` capture, a movement's optional `rig` is an index into the existing checksummed payload list. The payload is a self-contained movable drawing, limited to 72 MiB and counted against the 128 MiB project artwork budget. The frame's optional `rig_pose` stores joint and loose-piece angles. The rendered pictures, enabled state and timing remain usable independently. Existing files open without these additions. Use V1.8 to preserve them when saving. Older editors may discard unfamiliar fields.

Reopening to continue a pose requires the matching drawing space and view. Whole-movement refitting needs stored poses throughout and no conflicting layer motion. Editing the pixels of a frame removes its old pose association. A project with an embedded skeleton cannot use whole-project rescaling. Make a separate drawing at the new size first. A flattened movement has no inferred joint data. [Fitting guide](equipment-and-gallery.md) · [Runtime PNG and timing contract](artwork-export-formats.md)
