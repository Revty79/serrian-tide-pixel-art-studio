# Development roadmap

The [V1.9.0 stability review](v190-reliability.md) retains the V1.8.4 studio, including 2D and 3D work. The next step is independent owner testing with **Launch isolated testing.cmd**. Further changes need separate authorization.

The ten completed V1 passes established the core workflows. **[V1.8.4](v184-movement-completion.md) is ready for owner testing.** It adds reviewed layer corrections, optional overlap controls and explicit draft safeguards to the [1.8.3 progress controls](v183-progress-completion.md) and [1.8.2 thumbnail browser](v182-file-browser-completion.md). Further refinements depend on that review and separate authorization. [V1.6 character continuity](v2-character-continuity.md) · [V1.7 Anatomy & Pose](v17-anatomy-completion.md) · [V1.8 fitting and gallery](v18-fitting-completion.md)

## Movement review

Check [the preparation workflow](character-preparation.md) on the owner's artwork. Compare sleeve contact, fine details, movement into depth, foot placement and profile repairs against the supplied examples. Production acceptance remains open. Follow the detailed artwork requirements in AGENTS.md for every future character, clothing, equipment, posing and animation pass. Preserve independent human review alongside measured comparisons. A different deformation system, pose recognition changes, ground constraints and investigation of the intermittent Windows exit fault are candidates for separate authorization.

## Guided preparation and repair

The [1.8.1 refinement](v181-preparation-completion.md) covers checked directions, local placement, editable joint-guided selections, independent repairs, layered creation and movement checks. [Offline evaluation](offline-model-review.md) covers the two optional downloads. Review the owner's side-view drawing, brush usability, limb overlap, fitting, movement continuity and Windows shutdown behavior before selecting more work. A different model, broader segmentation, capacity changes and further workflow development remain outside this delivery.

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

## Delivered V2 refinements

V2 refinement 1 replaces the 512-pixel photo conversion limit and the frequency-only palette. The converter now preserves decoded pixels by default, uses the same verified 1–4,096 range for each detail and finished side, and shows the actual settings and colors for the current result. This release focuses on picture conversion. [V2 refinement 1 report](v2-picture-conversion.md)

V2 refinement 2 adds optional workspace help, 12 Academy learning paths, local exercise progress, and creative checklists for editable drawings, animations, and portable library projects. The sprite guide prepares independent artwork pieces and uses Animation Studio to move them, review real timed poses, and save or export. Online and offline pose requests use the existing provider and approval workflows. [V1.2.0 implementation and release receipt](v2-learning-and-sprites.md)

V2 refinement 3 gives AI poses a dedicated timeline destination and adds larger, persistent part preparation. It makes complete AI moves available to compatible GIF preview projects and opens the returned pictures as editable animations. The studio separates artistic style and detail, generation settings, and local finished sprite dimensions. [V1.3.0 implementation and release receipt](v2-animation-workflows.md)

V2 refinement 4 normalizes JPEG orientation, carries the approved finished size into movement creation, and previews the returned GIF before finishing. Local cleanup and shared placement produce a separate editable sprite. An animation can carry the approved character reference and multiple independently timed movements. Movement plans and measured readiness help users review complete actions and choose where to make corrections. Revised live AI appearance and movement quality remain subject to owner testing. [V1.4.0 implementation and release receipt](v2-game-ready-sprites.md)

V2 refinement 5 adds Character Production, approved references by view, group timeline editing, disabled-picture states, and a finished game preview. The owner-supplied movement library builds context-specific requests. Provider management separates credentials, capabilities, and allowances. Developer profiles and verified index cleanup keep test records out of ordinary artwork browsing. [V1.5.0 verification and release receipt](v2-character-production.md)

V2 refinement 6 lets characters hold approved references before producing movements, retains preparation settings, and reuses a movement plan across viewing directions. Normal application launches use the personal workspace. The current animation limits apply. [V1.6.0 verification](v2-character-continuity.md)

## Anatomy and posing

The V1.7 workspace supports local adult figure construction with a weighted 3D skeleton, reference posture estimation, editable pixel rendering, and integration with the existing animation formats. Movable drawings use independent source and working layers with a separate 2D skeleton. In either workflow, capture poses as editable frames, review their playback, then use Animation Studio for finishing and export. [Workspace guide](anatomy-and-pose-guide.md)

The first version uses a fixed documented adult asset family. Future qualification includes more body families, fitted garment meshes, visible-pixel separation for layered 3D renders, broader photo retargeting, and long-running resource tests on integrated graphics. A movable drawing's other views require other drawings. The current animation and drawing format limits still apply.

## V1.6 concerns to recheck in owner testing

Ember identified three concerns by inspecting the source. V1.8 addresses shared alignment and protects directional sources in the fitting workflows. Keep the full scenarios below open for review, including the older file and conflict dialogs. Reproduce each case with isolated synthetic artwork and profiles before classifying its impact. Use copies of fixtures for any save or conflict tests.

| Area | What to verify and preserve |
| --- | --- |
| Older character projects | Open a saved project with placement guides and approved references but without V1.6 preparation metadata. Verify that Character Settings uses the saved ground and origin and measures the standing size from the approved reference where needed. Reopening or accepting the dialog should preserve the established scale and alignment. |
| Shared preparation and placement guides | Change project alignment in each workspace and verify the other workspace and subsequent movements use the same saved values. Distinguish shared project alignment from deliberate movement-specific overrides. When the user rescales existing movements, preserve the approved reference and carry forward the effective production scale for future movements. |
| Directional reference save protection | Compare directional approval with the drawing editor's protected-source checks. Exercise the original reference path and the path of another approved source. Verify that conflict handling preserves both source files and allows the user to save an independent editable copy. |

The owner's practical review with Ember includes detailed character artwork, independent approved views, movement consistency, Equipment Studio, reusable and interchangeable equipment experiments, character and creature compatibility, environment and map artwork, and independent game and website export checks. Use the results to define and authorize later passes. [V2 refinement backlog](v2-refinement-backlog.md)

## Proposed production development

### Shared creation and configurable project profiles

The long-term direction is a standalone 2D studio for original artwork, reusable characters, creatures, equipment, environments, objects, effects, interfaces, and complete animated productions. Potential uses include games, websites, tabletop applications, animated stories, short films, larger productions, and education. Keep the studio independent of any particular game engine, website, commercial AI provider, and other Serrian Tide applications. Beginners should be able to use everyday language, visual previews, optional guidance, and practical lessons to create sophisticated work without programming. Experienced artists retain direct controls. Manual work, guided work, and local automation remain usable without paid AI.

Build on the shared drawing, editing, library, reference, animation, and export systems. Reuse independently editable characters, parts, equipment, environments, movements, and effects across workflows. Keep source files separate from the instances users place, transform, animate, or export. Applying a revised source to existing work requires the user's approval.

Investigate optional project profiles for style and detail, relative character scale, viewing directions, movement definitions, ground alignment and origins, named body and equipment attachments, compatible body families, creature anatomies, fitting and motion behavior, and export requirements. Artists choose the dimensions, proportions, frame counts, slots, and movement lists for each project, including original subjects with custom anatomy. Test fitting by equipment type and by the artwork available. A sword may use a rigid attachment, a cape may need independently animated parts, and fitted armor or a saddle can require body-specific fitting. Flattened AI frames may need manual or separately authored overlays to carry equipment.

### Animation clips and full scenes

Evaluate how frame-by-frame animation and independently movable artwork can work together in the existing Godot studio. A reusable movement clip represents one piece of motion. A production scene can arrange several clips and independently editable characters, props, and backgrounds. Give scenes a place to express timing, framing, and composition beyond the current character movement project.

Potential capabilities include reusable clips, connected moving parts, joints and attachments, keyframes with adjustable easing, layered timelines with independent tracks, several characters and objects, backgrounds, camera movement and framing, lighting and effects, storyboards and scene organization, synchronized audio and dialogue, subtitles, and finished video and animation exports. Evaluate architecture, compatibility, and resource costs before choosing storage formats, animation engines, or major dependencies. Keep the existing Godot application and creative systems as the foundation for that evaluation.

### Production-scale resources

V1.6 safeguards include 24 movements, 120 pictures per movement, 720 pictures per project, 128 MiB of compressed animation artwork, and 96 MiB of animation undo history. The release measured a fixture with shared artwork. Before proposing larger capacities, measure projects with independently stored artwork on representative Windows hardware. Evaluate efficient references and caching, loading only artwork needed for the operation, timeline rendering, memory-efficient undo and redo, incremental saving and recovery, reliable long playback, and large export jobs. Verify data safety and backward compatibility with existing editable files before advertising higher limits. [V1.6.0 capacity evidence](v2-character-continuity.md)

### V1.8 fitting and gallery delivered for owner testing

Use the shared gallery to open, import, place, approve or reuse a picture in the existing workspaces. It reads folders and library records locally and remembers each workflow's location. The standard picker remains available. Saved movements can play in the preview. Large previews and files without their own pixels have limits.

Fit clothing to compatible movable drawings. Keep prepared items and outfits separate from individual character copies. Captured 2D joint movements support new outfits on reopening. The separate layer export checks recombination. Flat pictures still need placement by hand. See the [guide](equipment-and-gallery.md), [format notes](anatomy-formats.md) and [test evidence and open issues](v18-fitting-completion.md).

The next step is comprehensive owner testing, including character alignment, protected references, outfit quality, gallery usability, and stability during long sessions and shutdown. Further changes require separate authorization.
