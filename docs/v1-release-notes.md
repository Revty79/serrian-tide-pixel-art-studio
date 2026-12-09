# Pixel Art Studio 1.0.0 V1 prototype

## Version 1.6.0

- Build a character from an existing drawing or picture and approve separate viewing references before making movements.
- Carry the character's standing scale, ground, placement, and reusable artistic details through approved views. Start a related movement with its original stages and timing.
- Use a named local instruction library, independent still and GIF preferences, and a larger review of the exact request.
- Open the usual artwork profile from either standard launcher. Open an approved reference as an independent editable copy.
- Resize timeline thumbnails, keep disabled pictures available to edit, and export with authored playback and consistent frame selection.

[Verification and Windows ZIP](v2-character-continuity.md) · [Beginner guide](beginner-guide.md)

Pixel Art Studio is a standalone Windows x64 desktop app. With the portable build you can draw original pixel artwork, turn a photograph into editable pixel art, make reusable pieces, animate artwork, assemble connected scenes, and organize and export them locally. Optional online and offline AI both open their results in the drawing editor.

- [Install and update on Windows](windows-install-and-update.md)
- [Learn the basics](beginner-guide.md) and [try the eight exercises](learning-exercises.md)
- [Check file and export formats](artwork-export-formats.md)
- [See what was verified and find the local Windows package](pass-10-completion.md)

## Changes in Pass 10

- Open automatic recovery copies of interrupted drawings, original and Fashion characters, animations, and specialized collections. An interrupted animation-frame drawing can be opened as a separate drawing and added back to the animation.
- Place editable copies directly from the searchable Artwork Library. Larger libraries can register, search, and place portable reusable artwork from folders on this computer.
- Import PNG and JPEG directly in Draw Artwork. Use Create Artwork when you want a conversion preview first.
- Preview a reversed rectangular selection more quickly at high resolutions. The selected pixels and transparency keep the same values.
- Open the expanded **Quick start** guide or use the release’s optional practice exercises.

## Verified limits and operations

| Area | V1 limits |
|---|---|
| Drawing | Each side independently from 1 through 4,096. Up to 32 layer entries, bounded by 256 MiB of painted layers and available system memory. Undo holds up to 48 actions and 96 MiB, depending on the changes. |
| Animation | Up to 24 movements, 120 frames per movement, 720 total, and 128 MiB stored artwork per project. File, sheet, and decode limits also apply. Move and time frames by hand or place separate pieces at key poses. |
| Specialized collection | Up to 128 records, 24 pictures per moving tile, 96 moving-tile pictures overall, and 80 MiB compact artwork data. Individual limits apply to boards and output sheets. |
| Library | The local shelf holds up to 512 pieces. The full catalog has a 10,000-record and 32 MiB index guard. The 5,000-record catalog and placement from a 650-piece library were exercised. |
| Portable project or backup | Up to 12,000 entries and 3 GiB of payload, with a 336 MiB limit for an individual artwork file. Preview shows the files being included. |
| Recovery | Up to 12 automatic copies and 768 MiB total. After roughly four quiet seconds, the app can keep a new copy, with at least 20 seconds between copies of the same work. Save important work normally. |
| Export | PNG, JPEG, WebP, animated PNG, profile-specific artwork sets, and original editable files. GIF and animated WebP are unavailable. The Atlas-ready profile is a versioned folder that another application can read. |
| Offline AI | SD 1.5 on the RX 6600, integrated Radeon from a Ryzen 5 5600G, and CPU. SDXL on the RX 6600. SD 1.5 also has reference-guided generation. SDXL uses description-based generation in the studio. Finished detail, edges, and palette often need hand edits. |

## Current limitations

The unsigned prototype has been tested on one Windows x64 computer. Another physical computer, broader GPU and driver combinations, assistive technology, and independent first-time usability testing remain open. Pixel-perfect style, consistent appearance across independent AI images, automatic anatomy, and universal clothing fitting require further work or manual adjustment. Suggested palettes, proportions, and demonstration artwork are optional.

Live OpenAI generation remains unverified. The studio supports manual drawing and local conversion without an account, and offline AI after local setup. Multi-user cloud storage and automatic program updates are outside this release.
