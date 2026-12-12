# Anatomy project and pose formats

## Editable 3D character

`.pixelanatomy` is a UTF-8 JSON object with `kind: "character"`, `version: 1`, and `asset_revision: 1`. It stores the adult foundation, morph values, surface colors, outfitting, independent left and right gear, bone rotations in degrees, and camera and rendering choices. The current and named movement plans store key poses at normalized times, duration, direction count, loop state, and any frame-time overrides. A matching copy of the program supplies the CC0 character assets. A portable character file contains no detector, reference picture, account details, or profile settings. The session's adult study access is requested again after reopening.

## Movable drawing

`.pixelrig` begins with eight ASCII bytes `PIXRIG1\n`, a little-endian 32-bit JSON length, and the UTF-8 JSON header. The header contains version 1, the ordered stable IDs of the separated layers, and the joint layout, drawing view, layer links, draw order, bend method, filtering, and pose. Two independent editable `.pixelstudio` payloads follow. Each is preceded by its little-endian 64-bit length. The first payload is the preserved source with its original layers. The second holds the working layers. Each payload uses the existing drawing validation and size rules. The load path checks the lengths and rejects unmatched layer IDs and cyclic joint connections. The format remains within the existing library package cap when included in an Artwork Library backup.

`.pixelskeleton` contains version 1 and ordered joint records. Points are normalized to the drawing's width and height so a template can be placed on a separate drawing. Applying it gives that copy its own joint layout and layer assignments.

## Reusable poses and editable animation

`.pixelpose` contains a JSON record with version 1. 3D poses carry allowed bone angles separate from body proportions. 2D poses contain planar angles, their drawing view and a skeleton signature. Matching a 3D pose to 2D projects a subset of turns into the selected view and requires visual review. Cross-view 2D transfer requires a new compatible drawing or manual corrections.

The existing `.pixelmotion` format stores rendered frames, layers and timing independently. Capture in-betweens use the source poses retained in the current capture session. Once a movement is saved as `.pixelmotion`, earlier rendered pixels are independently editable. A separately saved 3D movement plan can be rendered again without replacing existing timeline art.
