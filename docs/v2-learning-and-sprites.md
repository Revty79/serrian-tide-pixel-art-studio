# V1.2.0 interactive learning and animated sprites

## What shipped

**Help me use this screen** opens from the common header. The help describes the current tools, suggests a next action, explains how to save or recover, and shows an example. It covers Welcome, Draw Artwork, Create Artwork, Original Character, Fashion, Animation Studio, the sprite guide, Reusable artwork, and Artwork Library. The ten specialized studios use their own instructions for Terrain, Tilesets, Connected Sections, Buildings, Characters, Creatures, Equipment, Objects, Effects, and Icons and Interface. Contextual help is also available in export, portable package, restore, and online and offline AI setup dialogs.

The Academy has 16 lessons across 12 paths. Lessons highlight named controls in the real editor, account for scrollable panels, and provide Back, Next, Skip, Find tool, Pause, Restart, and Exit. Where a result can be checked, the lesson measures actions such as painting, saving, adding a layer, changing timing, or retaining a palette color. Learners review other steps themselves. Practice opens a separate window with its own artwork, exports, library, and recovery data. Progress, notes, and goals stay on the computer. The four guidance levels include workspace preferences and a studio-wide off setting. Safety messages, help requested by the user, and spending approvals remain available.

| Learning path | Lesson or exercise |
| --- | --- |
| Getting started | Draw, save, and export your first picture |
| Drawing fundamentals | Build an original object from shapes. Draw details on separate layers. |
| Pixel art techniques | Make small details readable. Convert a picture while keeping what matters. |
| Color theory | Make and apply a small color palette |
| Lighting, shading, and depth | Give a flat shape a lit side and a shadow |
| Materials and textures | Show what two objects are made of |
| Composition and perspective | Place objects at different depths |
| Character and creature creation | Invent an editable body shape. Make an original part reusable. |
| Animation | Make an object bounce or turn |
| Environments and world artwork | Repair a repeating surface |
| AI-assisted artwork | Plan an AI image without spending |
| Game and website artwork | Prepare artwork for the size people will use. Organize a project and make a portable copy. |

**Creative checklists** support names, ordered tasks and subtasks, notes, artwork links, to-do, completed, and not-applicable states, duplication, templates, and hiding completed entries. They persist in editable drawings, animations, and Artwork Library projects. Portable library projects keep checklist progress and remap links to artwork included in the package. **Artwork readiness** reports measured dimensions, layer locks, sampled transparency and contrast, animation counts and direction labels, neighboring tile-label differences, and section layout counts when applicable. The learner decides which findings matter.

**Turn a picture into an animated sprite** opens from Welcome, Draw Artwork, Create Artwork, Animation Studio, reusable artwork, and indexed artwork. The guide keeps an editable copy, lets the user mark and separate artwork pixels, set turning points and connections, choose a named direction and movement, then play a timed preview or edit the full timeline. Starter motion works on the chosen parts. Use a description or a compatible reference request to add one AI pose at a time. The AI workspace retains the original approval, preview, placement and stale-target checks. Picture preparation can use the local V1.1 converter.

## Online account setup

The setup panel links to project API keys, API billing, OpenAI usage, and key permissions. Use a project key with **Images → Write** for generation and edits. The project needs access to the image model and its own API billing. The studio displays the last estimate with reported usage and the current month's estimate against the local allowance. Actual charges come from OpenAI's usage page. [Managing projects in the API platform](https://help.openai.com/en/articles/9186755-managing-projects-in-the-api-platform) · [Image generation and edits](https://developers.openai.com/api/docs/guides/image-generation) · [Reviewing API usage and costs](https://help.openai.com/en/articles/10478918-reviewing-api-usage-and-costs)

Session-only is the default. On Windows, the user can ask the studio to remember the key for the signed-in Windows user. The credential is protected with Windows DPAPI. **Forget saved key** removes the stored copy and disconnects the session. A synthetic value verified encrypted storage and removal. [Windows DPAPI](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) · [API key safety](https://help.openai.com/en/articles/5112595-best-practices-for-api-key-safety)

## Windows walkthroughs

These were developer-run desktop checks using real rendered Windows controls, viewport mouse events for drawing and marking, and scripted selections at file dialogs.

| Scenario | Result |
| --- | --- |
| Beginner lesson | Welcome help, highlighting, original lighthouse drawing, shading, three custom colors, completed progress, pause, back, skip, repeat, save, and export. The isolated practice window left the open artwork unchanged. |
| Custom checklist | Created a list and subtasks, checked progress, saved and reopened it, then moved a project and its linked artwork through a portable package. |
| Walking character | Separated two legs and a boot from a flat picture, made the boot follow its leg, rendered distinct in-between pictures, then edited, saved, reopened, and exported 12 pictures. |
| Treasure chest | Cut out a lid, retained the base, painted an inside on a separate layer, and opened and closed the lid around a marked hinge. The base stayed in place. |
| Decorative compass | Preserved the start picture's fine pixels, rotated across 120 pictures, and exported the chosen image timing and play-once behavior. |
| Offline AI pose | SD1.5 generated a separate compass image. The user-facing placement and frame edit kept the result as an editable layer. The earlier picture and source drawing stayed unchanged through save, reopen, and export. |
| Online pose | Labeled simulated responses verified a reference in the request, allowance enforcement, independent approval, canceling, rejection, acceptance, and a regenerated result becoming stale when its draft closed. |

Evidence includes the [Academy](screenshots/v2-learning-and-sprites/01-academy.jpg), [guided drawing](screenshots/v2-learning-and-sprites/02-guided-drawing.jpg), [checklist](screenshots/v2-learning-and-sprites/03-checklist.jpg), [walking timeline](screenshots/v2-learning-and-sprites/04-walking-animation.jpg), [hinge preview](screenshots/v2-learning-and-sprites/05-hinged-sprite.jpg), [simulated online approval](screenshots/v2-learning-and-sprites/06-online-approval.jpg), and [genuine offline result](screenshots/v2-learning-and-sprites/07-genuine-offline-pose.jpg). The [original example sources, editable projects, and animated PNGs](../examples/v1.2-sprites/) can be explored independently.

The actual desktop run used the already-installed SD1.5 model and stable-diffusion.cpp on the development computer's AMD Radeon RX 6600 through Vulkan0. The 512 × 512 generation took 14.43 seconds in the source run and 14.49 seconds in the exported app. The result produced a recognizable compass with background pixels and details that differed from the starting compass. The provider kept the online usage ledger unchanged. The checkpoint was 4,265,146,304 bytes on disk. Separately, an actual SD1.5 runtime inference used a Windows AppContainer with zero network capabilities and produced a 512 × 512 lantern in 18.45 seconds with a peak process working set of 1,214.2 MiB. That test measured the isolated model process. The ordinary desktop placement run measured the product workflow with Windows networking available. [Prior hardware and network isolation checks](pass-4b-completion.md) · [Windows AppContainer capabilities](https://learn.microsoft.com/en-us/windows/win32/secauthz/implementing-an-appcontainer)

## Scope and limitations

- The Academy introduces each learning path. Advanced techniques such as detailed perspective construction, character anatomy, and judging material or motion quality use examples, manual inspection, and existing studio tools.
- Practical feedback is based on tool state, pixels, or project facts. Contrast, transparency, and identical consecutive frame observations use the preview sample. Pixel clusters, alignment, and aesthetic acceptability still require visual judgment.
- Flat artwork needs selections and sometimes painting hidden pixels. The guide's local starter patterns move, scale, or fade selected pieces. New viewpoints, complex shape changes, and realistic limbs may require separate drawings.
- The approved SD1.5 setup treats descriptions as input. Its generated look can change from one pose to the next and may require background removal and correction. Online pose image quality was not tested with paid requests. The owner's earlier report of a successful online treasure-chest generation does not establish live edit or animation quality.
- Original practice artwork and the example motions were selected for this refinement. They establish no permanent character, equipment, or animation specifications.
- Windows developer walkthroughs establish functionality on the tested machine at two sizes. Exercise subject choices, the starting guidance level, and the readiness observations are implementation choices. Separate usability testing and a new hardware compatibility study were outside this refinement.

## Reproduce the checks

All 12 previous suites passed 1,194 checks with zero failures, including 57 picture-conversion checks. The exported app passed 76 checks at 1,440 × 900 and 76 checks at 980 × 685. A separate 1,440 × 900 exported run with real SD1.5 passed 89 checks, and a separate compact process confirmed the four restart checks. The final ZIP's extracted app repeated the compact walkthrough and passed 16 additional packaged conversion checks at 793 × 426. Godot tracked 114.3 MiB peak allocations in the source desktop run with actual offline creation. The release export does not expose that allocation counter.

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
$root = (Resolve-Path 'build/v2-refinement2').Path
$models = (Resolve-Path 'build/offline-ai-validation/store').Path
foreach ($suite in @('pass_1','pass_2','pass_3','pass_4','pass_4b','pass_5','pass_6','pass_7','pass_8','pass_9','pass_10','v2_picture_conversion')) {
    & $godot --headless --path . --script "res://tests/$suite.gd"
}
& $godot --headless --path . --script res://tests/v2_learning_and_sprites.gd -- --receipt (Join-Path $root 'headless')
& $godot --path . --resolution 1440x900 --script res://tests/v2_learning_and_sprites.gd -- --receipt (Join-Path $root 'desktop') --real --models $models
& $godot --path . --resolution 980x685 --script res://tests/v2_learning_and_sprites.gd -- --receipt (Join-Path $root 'compact')
& '.\tools\build_windows.ps1'
```

For the exported app walkthrough, use the extracted `Pixel Art Studio.exe` with `--resolution 980x685 --script <absolute path to tests/v2_learning_and_sprites.gd> -- --receipt <absolute test folder>`. Use 1,440 × 900 for the regular-size window and `--real --models <absolute installed model store>` to repeat the actual SD1.5 test. Run again with `--check-restart` and the same receipt folder to confirm persisted guidance. The [previous converter receipt](v2-picture-conversion.md) gives the packaged map verification command.

The isolated inference used the existing Windows test harness:

```powershell
$engine = Join-Path $models 'runtime/master-1203-da1c031-vulkan/sd-cli.exe'
$weights = Join-Path $models 'models/v1-5-pruned-emaonly.safetensors'
python tests/windows_offline_verification.py v12-sd15-lantern $engine --mode img_gen --model $weights --prompt 'Small blue glass pixel art lantern, front view, one glowing amber flame, single isolated object, plain dark ground, crisp edges' --output '@OUTPUT@\v12-isolated-lantern.png' --width 512 --height 512 --steps 20 --seed 80501 --sampling-method euler_a --backend vulkan0 --threads 6 --log-level verbose
```

## Windows x64 package

| Field | Verified value |
| --- | --- |
| Version | 1.2.0 |
| Windows ZIP | `D:\serrian-tide-pixel-art-studio\build\release\Pixel Art Studio 1.2.0 Windows x64 82892d3e41.zip` |
| ZIP size | 35,745,416 bytes |
| SHA-256 | `20590F4DC69EDE968A64BC9ED6C91F427A240299999247792F97956565AC6B50` |
| Contents | Pixel Art Studio.exe, Pixel Art Studio.pck, Start here.md, Godot license and notices |

The EXE and PCK matched the full desktop test build byte for byte after the bundled startup guide was updated. The final compact and conversion runs used the package listed above. Extract the ZIP, then launch **Pixel Art Studio.exe** beside its PCK. Personal files, account keys, and model installations belong in separate storage locations.
