# Development roadmap

V1 is the standalone working prototype. The ten passes build the core creative workflows before the owner's extended usability testing and production refinement.

## Original creation and Fashion Studio

The studio's primary purpose is to help people create original editable artwork, including people who have never drawn. Original Character starts with an empty page. Its guides help the user build new shapes, fill separate parts, and try simple local lighting before refining the result in Draw Artwork.

Fashion Studio keeps existing demonstration characters, saved choices, drawing copies, and exports. Pass 6 adds original bodies and reusable artwork for dressing and equipping a custom character. Connections, previews, and manual adjustments help users fit their own pieces. The studio keeps proportions and equipment rules up to the artist.

## General-purpose creation

The **Create Artwork** workspace accepts any subject written in everyday language. Optional questions, style choices, and references can help the user express the idea. The shared workflow compares the result with the original and lets the user open it as a new drawing or add it as a layer. Selected-area edits can protect surrounding pixels locally. Generated images start as an editable layer and can be refined with the existing drawing tools.

Pass 4 delivers local PNG and JPEG pixel conversion and optional online OpenAI image creation and editing. API requests and stored results use the same provider interface as future offline models. Online requests show what will be sent and require approval. A local monthly allowance tracks estimates and can pause online requests. Local conversion changes pixel detail and colors directly on the computer. AI can reinterpret the picture artistically. See the [Pass 4 verification report](pass-4-completion.md).

Pass 4B adds stable-diffusion.cpp on Windows x64. Start with Stable Diffusion 1.5 for lower working-memory needs and processor-only generation. Stable Diffusion XL is the optional higher-resolution package. **Offline AI** checks the hardware on each computer, lists package sizes, verifies downloads and transferred files, and lets users select, test, and remove models. Offline generation runs on the machine even when a paid provider is configured. See the [Pass 4B report and runtime measurements](pass-4b-completion.md).

Pass 5 adds an editable layer plan and shared placement for generated, imported, or copied artwork. Selection tools preserve the exact pixels picked across brush work and compatible AI edits. Local tools reshape pieces and preview color changes, simple lighting, background isolation, and pixel conversion. Drawing references remain separate from painted layers. Optional palettes and geometric drawing tools support arbitrary subjects. See the [Pass 5 completion report](pass-5-completion.md).

Pass 6 adds a local artwork library. Single images, layered pieces, and assemblies can be reused with optional connection points, intended size, default placement, viewing direction, and fit labels. Copies remain editable and hold their own pixels and placement. The library can preview an explicit update to a newer source revision. See the [Pass 6 completion report](pass-6-completion.md).

Pass 7 adds Animation Studio for hand-drawn frames and motion built from artwork pieces. It supports custom movement and direction names, connected motion, important poses with timing and easing, per-frame edits, nearby-picture comparison, and portable projects. Sprite sheets, individual PNG files, and animated PNG exports keep the editable project available for later work. See the [Pass 7 completion report](pass-7-completion.md).

Pass 8 adds Terrain, Tileset, Connected Sections, Building, Character, Creature, Equipment, Object, Effects, and Icon & Interface workspaces. Users can check repeats and clean up joins, label tiles and test the connections, compare independently editable sections, and mark which parts of a frame preserve their pixels when resized. Goal-specific guidance and previews use the existing drawing, component, animation, and AI tools. A portable collection stores related editable artwork, positions, and optional style notes. See the [Pass 8 completion report](pass-8-completion.md).

Pass 9 adds a unified local catalog with named projects, nested collections, searchable notes, favorites, archives, named revisions, and independent variations. Export profiles prepare finished artwork for general use, Godot, Phaser, websites, and a versioned Atlas-ready interchange folder. Verified backup and transfer packages contain editable files and catalog organization. See the [Pass 9 completion report](pass-9-completion.md).

Pass 10 integrates automatic recovery, direct component placement from the larger catalog, direct JPEG import, and a faster preview for large reversed rectangular selections. It prepares the Windows x64 V1 prototype, with its portable launch and update procedure, optional learning resources, and repeated compatibility checks. See the [pass inventory](v1-requirements.md) and the [Pass 10 verification report](pass-10-completion.md).

## Drawing engine delivered in Pass 3

Each side can range independently from 1 through 4,096 pixels. The drawing presets include 2,048 and 4,096 pixels. The controls keep the following operations separate.

| Action | Effect |
| --- | --- |
| Look closer or farther away | Changes the view while keeping the saved pixels and dimensions. |
| Make the drawing larger or smaller | Scales the drawn pixels with nearest-neighbor sampling. The preview shows the result before applying it. |
| Change the amount of drawing space | Adds transparent room or crops the edges. The placement control determines how the artwork sits in the new space. |
| Choose the size of the finished picture | Saves a separate picture at the chosen size. The editable drawing keeps its original dimensions and layers. |

Adding a new artistic detail uses the drawing tools. Optional physical size notes travel with reusable pieces and play the intended role when a game reads and uses them.

### Resource model

- Small drawings keep their existing layer textures. Large drawings create a pixel buffer when a layer is first painted, render visible regions in 512-pixel sections, and rebuild affected sections when the drawing changes.
- Painted layer storage is limited to 256 MiB per drawing. A full 4,096 × 4,096 RGBA layer uses 64 MiB. This permits four painted layers at maximum size, with up to 32 layer entries including clear layers. Physical memory available on the device can lower that limit.
- Drawing history stores affected 64-pixel blocks and charges memory by the actual retained images. History is capped at 96 MiB and 48 actions. A change of drawing dimensions can be declined when the previous layers cannot fit safely in Undo.
- Old drawing files remain readable. Large drawings and saved original characters write one layer PNG at a time with a compact header. An original character file includes the editable shapes and pixel artwork together. The studio replaces an existing file only after the new file has been written.
- Rectangular selections store four bounds. Irregular selections store a bit per pixel inside their bounds. Copies and transforms work with the affected image region. Large selection calculations and artwork adjustment previews can run while the interface redraws.
- Artwork files that embed a drawing reference use a streamed version 3 header. Earlier version 1 and 2 files still load. Editable plans, locks, and visibility strength are saved with the drawing. Reference images are retained separately from the 256 MiB painted layer allowance and are measured when an old reference enters Undo.
- Original creations use separate raster layers for each part when they fit comfortably in memory. At larger sizes the drawing copy groups parts into lower body, upper body, and head. The saved construction keeps each shape editable at every size.
- Version 4 artwork stores compact PNG regions with canvas offsets. Reusable pieces and assemblies use the same validated, versioned project format and also carry source identity, revision and connection notes. A placed piece can use several small editable layers on a large canvas. Painting directly into a compact layer can expand that layer to the drawing dimensions. The current painted-layer and Undo budgets still apply.
- Editable animation packages embed compact, checksummed PNG regions and share unchanged frame captures. Playback builds bounded previews. Editing an individual frame uses the same drawing engine. A sheet over the PNG size limit can be split while keeping its pixels and frame timing.

The [Pass 3 completion report](pass-3-completion.md) records measured Windows examples and screenshots. Future gains in crop size, history depth, or layer counts should be justified by actual tests before the studio offers those larger workloads. [Godot 4.5 ImageTexture documentation](https://docs.godotengine.org/en/4.5/classes/class_imagetexture.html)

## Future artwork tools

Production refinement and owner usability review follow the authorized prototype passes. Connected artwork sections use user-chosen positions and footprints. The standalone studio keeps each drawing editable and uses local files.

The [V2 backlog](v2-refinement-backlog.md) is available for review after practical use of V1.

V2 refinement 1 replaces the 512-pixel photo conversion limit and the frequency-only palette. The converter now preserves decoded pixels by default, uses the same verified 1–4,096 range for each detail and finished side, and shows the actual settings and colors for the current result. This release focuses on picture conversion. [V2 refinement 1 report](v2-picture-conversion.md)

V2 refinement 2 adds optional workspace help, 12 Academy learning paths, local exercise progress, and creative checklists for editable drawings, animations, and portable library projects. The sprite guide prepares independent artwork pieces and uses Animation Studio to move them, review real timed poses, and save or export. Online and offline pose requests use the existing provider and approval workflows. [V1.2.0 implementation and release receipt](v2-learning-and-sprites.md)

V2 refinement 3 gives AI poses a dedicated timeline destination and adds larger, persistent part preparation. It makes complete AI moves available to compatible GIF preview projects and opens the returned pictures as editable animations. The studio separates artistic style and detail, generation settings, and local finished sprite dimensions. [V1.3.0 implementation and release receipt](v2-animation-workflows.md)

V2 refinement 4 normalizes JPEG orientation, carries the approved finished size into movement creation, and previews the returned GIF before finishing. Local cleanup and shared placement produce a separate editable sprite. An animation can carry the approved character reference and multiple independently timed movements. Movement plans and measured readiness help users review complete actions and choose where to make corrections. Revised live AI appearance and movement quality remain subject to owner testing. [V1.4.0 implementation and release receipt](v2-game-ready-sprites.md)

V2 refinement 5 adds Character Production, approved references by view, group timeline editing, disabled-picture states, and a finished game preview. The owner-supplied movement library builds context-specific requests. Provider management separates credentials, capabilities, and allowances. Developer profiles and verified index cleanup keep test records out of ordinary artwork browsing. [V1.5.0 verification and release receipt](v2-character-production.md)

V2 refinement 6 lets characters hold approved references before producing movements, retains preparation settings, and reuses a movement plan across viewing directions. Normal application launches use the personal workspace. The 24-movement, 720-picture, and compressed-memory limits remain. A future capacity pass can profile independently stored drawings, background thumbnails, undo, and sheet paging with varied casts and longer animation projects before increasing those limits. [V1.6.0 verification](v2-character-continuity.md)
