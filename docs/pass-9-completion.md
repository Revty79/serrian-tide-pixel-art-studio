# Pass 9 completion report

Verified on Windows on December 7, 2026. The starting revision was published Pass 8 commit `34ec594e91ca2ec53250212d7f72a62ca55fd20e`. [Published Pass 9 history](https://github.com/Revty79/serrian-tide-pixel-art-studio/commits/main/docs/pass-9-completion.md)

## Delivered

- **Artwork Library** links editable drawings, original and Fashion characters, pieces, assemblies, animations, specialized collections, exported artwork, references, and saved AI results. Existing reusable pieces and eligible history pictures keep their source files. Add older artwork or a folder explicitly. Browse pages, filter by name or metadata, or mark favorites and archive unused items. The preview and details pane show relevant layers, movements, dimensions, connections, source, and recorded exports.
- **Projects and collections** hold links to artwork. One item can appear in several projects, nested collections, and copied arrangements. Optional preferences include a cover, palettes, style references, intended scale, sizes, viewpoint, lighting, timing, naming, export settings, and project notes. Differences in recorded character and tile sizes or viewpoint can appear in export review. The collection comparison provides a common display view, small-image actual pixels, recorded physical scale for compatible units, a baseline, grid and background.
- **Revisions** keep named snapshots of saved artwork, including approved copies. Preview the current and historical pictures, recover a snapshot as an independently editable copy, or remove an unwanted historical snapshot with confirmation. Project-specific variants and imported copies preserve the originals.
- **Export selected** plans finished, editable, layered, frame, sprite sheet, APNG, tile, section, and interface output. General game artwork, Godot, Phaser, Website, and Atlas-ready profiles provide starting settings. Named profiles can be edited or duplicated. The review lists sizes, files, movements, and conflicts before writing. Jobs run in the background and report completed files after cancellation or a write failure. [Export profiles and formats](artwork-export-formats.md)
- **Move & back up** previews portable project and library backups, verifies file checksums, and restores to a separate library or adds independent copies to the current one. It preserves project organization, editable formats, and chosen named revisions. Storage shows linked files, recorded exports, revisions, history, thumbnails, backups in the working folder, and offline model packages separately. The thumbnail cache can be cleared, and older AI history can be managed through its existing controls. [Portable package format](portable-artwork-packages.md)

## Windows developer walkthroughs

The desktop suite exercised the actual standalone application at both supported window sizes. Phaser and website tests ran in a local Chromium browser against files emitted by the studio. Godot verification used a separate local project. The walkthroughs used new test artwork created for this pass. Independent owner usability testing remains open.

| Walkthrough | Observed result |
| --- | --- |
| A. Bracken Reach game project | Created a named project, organized original character, equipment, props, terrain, animation and interface artwork, filtered by saved details, compared pieces, recorded optional standards, and reopened the project. [Project](screenshots/pass-9/01-game-artwork-project.jpg) · [Comparison](screenshots/pass-9/02-artwork-comparison.jpg) |
| B. Original character | Exported the Watch Keeper assembly as a transparent image and two directional movements as sprite sheets. Reloaded the sheet companion, separately saved PNG pictures for the front movement, and verified the authored count, direction, and timing. [Export from the library](screenshots/pass-9/03-character-export-preview.jpg) |
| C. Godot | Imported the exported PNGs and generated helper into an independent Godot 4.5.2 project. It instantiated SpriteFrames with two movements, 3 and 2 pictures, a pixel origin of (36, 48), and 72, 110, and 174 ms durations for the first movement. AnimatedSprite2D played and changed frames. [Independent Godot project](screenshots/pass-9/godot-import-playback.jpg) |
| D. Phaser | Phaser 3.90 loaded three PNG atlas pages and their JSON Hash files. It created two movements, advanced through three distinct front frames, and read the second movement's two frames. The front timings were 72, 110, and 174 ms and the frame pivot was (0.5, 0.5). [Studio export review](screenshots/pass-9/04-phaser-split-sheet-plan.jpg) · [Phaser playback](screenshots/pass-9/phaser-real-browser.jpg) |
| E. Atlas-ready interchange | An independent reader checked four entries, ten PNGs, three tile rectangles and edge labels, two regional positions, and a two-picture animated water tile. The east region has 76 × 96 detailed pixels within a 38 × 48 footprint. [Atlas-ready file review](screenshots/pass-9/05-atlas-package-file-review.jpg) |
| F. Website | Read a 32-pixel WebP with clear corner pixels, a 48-pixel JPEG with a chosen background, a repeating tile texture, a CSS sliced frame, and a separate 74 × 40 panel in the local browser. A separate decoder verified the 32 × 32 APNG had three distinct transparent frames with 72, 110, and 174 ms delays. [Studio export review](screenshots/pass-9/06-website-pictures-and-interface-plan.jpg) · [Local website example](screenshots/pass-9/website-real-browser.jpg) |
| G. Portable project | Checked nine artwork payloads and six collection arrangements. Imported into an isolated library, reopened editable layers and assembly relationships, and changed an imported piece while checking the source file's hash. [Portable size preview](screenshots/pass-9/07-portable-project-size-preview.jpg) · [Import preview](screenshots/pass-9/08-portable-import-review.jpg) |
| H. Backup and restore | Independently verified eleven files, two projects and six collections, including named approved revision history. Restored into a separate library. A second import with matching identities added independent copies. Damaged and unsafe file names were rejected. [Backup contents](screenshots/pass-9/09-verified-backup-preview.jpg) · [Isolated restore review](screenshots/pass-9/10-isolated-restore-preview.jpg) |
| I. Large library | Browsed a separately generated, clearly synthetic test set with 5,000 pictures and catalog entries. Used searches and several pages, with lazy thumbnail loading. Exported 24 images. [Synthetic search and browsing fixture](screenshots/pass-9/11-synthetic-library-5000.jpg) |
| J. Offline artwork | Generated a mushroom lamp with installed Stable Diffusion 1.5. Added an editable correction layer, saved it to a specific game collection, and exported the saved picture through the library without initiating another generation. [Actual offline result](screenshots/pass-9/12-real-offline-artwork.jpg) · [Saved in a project](screenshots/pass-9/13-offline-artwork-saved-to-project.jpg) |

[Export review at 980 × 685](screenshots/pass-9/compact-export-preview.jpg)

## Measurements and verification

The clean baseline passed all nine previous headless suites before implementation. The Windows walkthroughs used Godot 4.5.2 Compatibility and an AMD Radeon RX 6600. The installed Stable Diffusion 1.5 model used Vulkan0 in both final desktop runs. The renderer test project and browser examples read actual generated files. No actual OpenAI request or API credit was used. The application explicitly simulated the online approval, response labeling, and provider independence checks.

The final headless startup and all **1,100 checks** passed. Counts by suite were 102, 114, 65, 92, 13, 101, 216, 87, 193, and 117 for Passes 1, 2, 3, 4, 4B, 5, 6, 7, 8, and 9. Pass 7 desktop ran 98 checks at each window size. Pass 8 desktop ran 219 checks at each size with the earlier provider simulations. Both desktop regression suites finished with zero failures.

| Measurement | Observed on the development computer |
| --- | --- |
| 5,000 synthetic records | 1,727 ms to index, 194 ms to reopen, 131.7 ms to filter the broad result, and 32.2 ms for a targeted search |
| Lazy thumbnails and page scrolling | 168 ms for the first page, 200 ms for four more pages, with up to 120 textures retained |
| Batch of synthetic pictures | 93 ms to write 24 PNGs from the indexed library |
| Pass 9 Windows at 1,440 × 900 | 152 checks passed, including the large library. Godot tracked allocation peak 153.6 MiB. |
| Pass 9 Windows at 980 × 685 | 141 checks passed. Godot tracked allocation peak 103.5 MiB. |
| In-app SD 1.5 generation | 14.76 seconds and 14.53 seconds respectively, at 512 × 512 |
| Network-isolated SD 1.5 inference | 19.33 seconds and 1,213.9 MiB peak Windows working set for the inference process |

The host HTTPS probe returned HTTP 200. In a Windows AppContainer with zero capabilities, the same probe failed to connect with exit code 7. The inference executable produced a new 512 × 512 image with seed 90917 inside that isolation. Its SHA-256 was `3570b1de2676dd9be67554008794b5e9d916a3305fa47f0ddfaed3b6ef9fc83f`. Runtime installation and licensing remain documented in Pass 4B. [Offline model package and device details](pass-4b-completion.md)

## Commands

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in '1','2','3','4','4b','5','6','7','8','9') {
    & $godot --headless --path . --script "res://tests/pass_${suite}.gd"
}
$models = (Resolve-Path 'build/offline-ai-validation/store').Path
& $godot --path . --resolution 1440x900 --script res://tests/pass_9.gd --quit-after 18000 -- --desktop --real --large --model-dir $models
& $godot --path . --resolution 980x685 --script res://tests/pass_9.gd --quit-after 16000 -- --desktop --real --model-dir $models
foreach ($suite in '7','8') {
    foreach ($screen in '1440x900','980x685') {
        & $godot --path . --resolution $screen --script "res://tests/pass_${suite}.gd" --quit-after 14000 -- --desktop
    }
}
```

```powershell
$run = 'build/pass-9-ace118a971'
python tests/verify_artwork_package.py atlas "$run/atlas/atlas-manifest.json"
python tests/verify_artwork_package.py portable "$run/bracken.pixelpack"
python tests/verify_artwork_package.py portable "$run/bracken.pixelbackup"
python tests/verify_animated_png.py "$run/web/bracken-keeper-movements-01.png" --plays 0 --durations 72 110 174
npm install --prefix build/pass-9-browser --no-audit --no-fund phaser@3.90.0 playwright-core
node tests/pass_9_browser.mjs $run
$project = "$run/godot"
@'
[application]
config/name="Independent Pass 9 art verification"
[rendering]
renderer/rendering_method="gl_compatibility"
'@ | Set-Content -Encoding ascii -LiteralPath "$project/project.godot"
Copy-Item -LiteralPath 'tests/pass_9_godot.gd' -Destination "$project/art-verification.gd"
& $godot --path $project --resolution 700x490 --script res://art-verification.gd --quit-after 2500
```

```powershell
$offline = (Resolve-Path 'build/offline-ai-validation').Path
$engine = Join-Path $offline 'vulkan/sd-cli.exe'
$weights = Join-Path $offline 'packages/v1-5-pruned-emaonly.safetensors'
curl.exe --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass9-network (Get-Command curl.exe).Source --head --connect-timeout 6 --resolve example.com:443:104.20.23.154 https://example.com
python tests/windows_offline_verification.py pass9-mushroom-lamp $engine --mode img_gen --model $weights --prompt 'Create one tiny colorful mushroom street lamp with mint green metal and a warm amber light, isolated on a flat lavender background, pixel game prop, clear silhouette and original handmade appearance, no letters' --negative-prompt 'text, watermark, signature, extra lamps' --output '@OUTPUT@\pass9-mushroom-lamp.png' --width 512 --height 512 --steps 20 --seed 90917 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

## Decisions, limits, and remaining verification

- The unified catalog has a 10,000-record guard, a 32 MiB metadata budget, 30 thumbnails per page, and 120 in-memory thumbnail entries. The measured library contains 5,000 real synthetic image files. The existing separate reusable placement shelf retains its 512 directly managed pieces. The catalog can link other editable pieces and assemblies at larger scale.
- Projects and collections are local links. Each named revision is an explicit file snapshot with a 16-per-item limit and a 2 GiB library allowance. Restoring a revision creates an independent file linked to the earlier entry. Recorded date added indicates catalog registration. The edited date comes from the source filesystem.
- Export batches are limited to 96 artwork groups and 5,120 output files. File conflicts are handled as coherent artwork groups. Cancelled or interrupted work can leave already published files in the destination. Dense source artwork may require working memory to decode the active group.
- The Godot profile has an independently tested SpriteFrames helper. Tile connections and interface regions use documented generic metadata. Phaser compatibility was exercised on 3.90. The Atlas-ready profile uses a proposed artwork interchange format validated independently. CSS for edges and center with different repeat modes leaves the center to the consumer. GIF and animated WebP remain outside the verified formats. The art editor still supports up to 4,096 pixels per side subject to its layer and memory limits.
- Transfer and backup verification used separate library folders on the development PC. A second physical computer, other graphics devices, independent human usability, and live OpenAI use remain open. The catalog's storage figures for finished files reflect its recorded exports and the backup estimate covers the working folder.
- Development runs caught modal text that collapsed at a narrow window, an invalid threaded argument order, and PNG header verification that read fewer bytes than required. These were corrected and retested in the final application and independent readers.
