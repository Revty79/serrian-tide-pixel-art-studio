# Pass 2 completion report

Pixel Art Studio runs locally from the Windows [launcher](../Launch%20Pixel%20Art%20Studio.cmd) in `D:\serrian-tide-pixel-art-studio`. Double-click **Launch Pixel Art Studio.cmd**. The [README](../README.md#launch-on-windows) has the Godot 4.5.2 setup and PowerShell command for a fresh checkout.

## Owner review update

Character Builder begins with the character's role, then asks what their hair should look like, what they should wear, and what they should carry. The guide explains one recommendation per question. Equipment sets apply several compatible parts together and undo as one change. The individual control pages are still available, and the page-specific detail links return to guidance automatically when the user moves to the next step.

The Character Builder includes the full 1,024 × 1,536 scout source PNG and uses a 400 × 640 version for preview, editable layers, and export. The starting scout shows the source outfit, with equipment choices offered later in the guide. The builder assembles separate body, clothing, armor, hair, weapon, shield, and accessory layers. Previously saved characters keep their choices and render them using the revised temporary art. Existing drawing copies and finished images keep the pixels saved in those files.

All 93 Pass 1 and 114 revised Pass 2 checks passed using the commands below. The automated guide walkthrough reached an editable save and a transparent export. The artwork check compares the live composition against the sampled source, including color and transparency. The Windows Compatibility rendering check captured the revised starting scout at the normal window size. Earlier desktop tests exercised role changes, reopening, optional color choices, and switching equipment sets. [Current starting scout](screenshots/pass-2/guide-start.jpg) · [Appearance walkthrough](screenshots/pass-2/guide-appearance.jpg) · [Equipment walkthrough](screenshots/pass-2/guide-equipment.jpg)

The base cutout was created with built-in ImageGen. The workspace asset is the original image used to prepare the editable sprite. [Original scout artwork](../assets/character/trail-scout.png)

<details>
<summary>Source art prompt</summary>

Use case: stylized-concept. Asset type: one temporary, original character sprite for a layered desktop pixel-art editor. Create a single full-body mature adult human fantasy trail scout, facing slightly screen right, neutral standing pose, arms relaxed slightly away from torso with both hands easy to see for later equipment overlays. Realistic adult proportions approximately seven heads tall. Short, neatly swept dark espresso hair, medium warm tan skin, clean-shaven, forest teal fitted collared adventurer's coat or tunic with modest brown leather utility belt, sleeves rolled just above forearms, charcoal fitted trousers and rich worn brown shin-high boots. Intricate tactile tailoring and boot construction, handsome angular face, asymmetric folds, expressive silhouette, carefully placed highlights. Outfit reads teal cloth and brown leather, with dark gray trousers clearly distinct. Fantasy tactics game sprite craft, deliberate sharp square pixels, selective outline, sculpted high-contrast light from upper left, judicious highlights, grounded muted jewel tones. World-class hand-pixeled art direction with clusters that read well at an effective sprite height of about 150 pixels. Put the entire subject in the center of the image with enough empty padding around top, bottom, and both sides. Truly transparent background, no floor or cast ground shadow. One character only. No armor plates, cloak, weapons, shields, jewelry, objects, grid, drop shadow, labels, or text. Avoid chibi, oversized head or hands, glossy airbrushed edges, photographic realism, modern styling, dramatic action poses, and excessive outlines.

</details>

## Initial delivery

## Implemented

- Welcome keeps the existing dark layout and layered example. It offers guided character creation, drawing from scratch, opening saved work, importing pictures, recently opened files, and optional help. Future categories, including Create with AI, appear under **Coming later**.
- Character Builder has six steps, three pictured starting looks, and a live preview. Users can name their character and choose skin color, hair, facial features, build, clothing, armor, weapons, shields, and accessories. Back, Next, step tabs, and Skip for now preserve current choices.
- Characters save as editable files and reopen with their own names, appearance, equipment, and layer visibility. Finished PNGs preserve transparency. Duplication creates an independent variation. A drawing copy opens in Draw Artwork with seven separate layers.
- Undo, redo, page resets, whole-character confirmation, and save warnings protect experimentation. Switching workspaces preserves both the current drawing and the current character. A duplicate uses a new file name. A directly imported picture is protected from being overwritten by the export command.
- Manual editing keeps the existing project format, layers, drawing tools, and shortcuts. Tool names, status text, and save and import guidance use everyday wording. Quick start remains available even when extra guidance is turned off.

## Verification

The Pass 1 report and source were reviewed before changes. The baseline launch and all 93 existing checks passed. The updated application passed the same suite and opened a real two-layer file saved by Pass 1 in both the automated suite and the Windows application.

Run from the repository root:

```powershell
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --quit-after 3
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_1.gd
& '.\.tools\Godot_v4.5.2-stable_win64_console.exe' --headless --path . --script res://tests/pass_2.gd
```

| Check | Observed result |
| --- | --- |
| Project launch | Godot 4.5.2 launched and exited cleanly. The Windows desktop smoke test used the Compatibility renderer on an AMD Radeon RX 6600. |
| Pass 1 drawing regression | 93 checks passed. Covers drawing, erase, fill, shapes, layers, history, PNG import and export, and editable project round-trips. |
| Pass 2 workflow suite | 78 checks passed. Covers the guided steps, visual choices, live preview, reset confirmation and undo, independent saves, duplicate protection, export, manual copy, existing file compatibility, and saved help settings. |
| Windows developer walkthrough | Created **Juniper Guard** from Welcome without drawing pixels. Named it, chose a pictured starting look, changed its hair, clothing color, and shield, reviewed it, saved its editable choices, and exported a finished picture. |
| Independent saves and editing | Saved a variation with a staff and reopened the original with its longsword. Opened the original as seven drawing layers, painted on the drawing copy, returned to the unchanged character, and used **Save and continue** to save the drawing before closing. Reopened the original after restarting the app. |
| Transparency | Inspected the PNG written by the desktop walkthrough. It measured 52 × 76 pixels, with alpha 0 at an empty corner and alpha 255 on the face. |
| Smaller window | At a 980 × 685 client area, equipment could be scrolled to its final choices, Back and Next remained available, and Quick start fit and could be dismissed. Extra guidance could be turned off from the guide. |

This was a developer walkthrough. Human usability testing remains for owner review.

## Walkthrough findings and corrections

| Where a newcomer could get stuck | Change |
| --- | --- |
| Finding a working option among future categories | The welcome screen separates working actions from **Coming later** examples. |
| Knowing that a starting look is editable and which look applies | The starting step explains that its parts can be changed. The gallery highlights the selected look without naming a different default in the instructions. |
| Comparing similar choices without knowing their names | The galleries show pictured parts, the build thumbnails isolate the arms, and relevant thumbnail colors update when the user changes a swatch. The live preview shows the assembled result. |
| Understanding the reset scope | **Reset this page** restores just that page. Changing the starting look over existing customizations and resetting the entire character both require confirmation and can be undone. |
| Understanding a drawing size or finding a drawing tool | The size dialog describes a pixel as a small square. **Fill Area**, **Pick a Color**, **Fit View**, and the cursor's **Across** and **Down** labels describe the effect directly. |
| Choosing between saving, exporting, and drawing on the picture | Finish describes what each action produces and where the editable version stays. The chooser suggests the filename and corresponding file type. |

## Decisions and limits

- Editable characters use a small versioned `.pixelcharacter` file that stores the name, starting look, choices, and visibility. Manual copies use the existing `.pixelstudio` drawing format. The character and drawing are independently editable after copying.
- One character and one drawing can stay open side by side as workspaces. Recent files record up to five local paths. Undo histories live in the active session.
- The temporary choices are limited to the shown parts. More body shapes, production art, and systematic equipment fitting are future work. The timeline still shows sample frames and the future workspaces still show previews.
- At the minimum Windows size, galleries, welcome content, and the last navigation tabs use scrolling. Standard file choosers show folder locations and file types. Testing in this pass covered Windows.
- No open functional defects were found in the verified flows. The current drawing limit is 1,024 pixels per side. The [Pass 3 roadmap](development-roadmap.md) documents the approved 4,096 × 4,096 target, distinct size controls, memory and storage estimates, and the tests required before offering the larger sizes. The artwork engine expansion is planned for Pass 3.

## Initial delivery screenshots

[Welcome](screenshots/pass-2/welcome.jpg) · [Appearance](screenshots/pass-2/appearance.jpg) · [Equipment](screenshots/pass-2/equipment.jpg) · [Finish](screenshots/pass-2/finish.jpg) · [Drawing copy](screenshots/pass-2/drawing-copy.jpg) · [Small window](screenshots/pass-2/small-window.jpg) · [Pass 1 compatibility](screenshots/pass-2/pass-1-compatibility.jpg)
