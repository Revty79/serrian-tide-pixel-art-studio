# V1.3.0 animation workflow and sprite detail refinement

## Corrections verified

The former guided-pose path called `edit_frame()` and sent the result through the ordinary drawing layer picker. Visiting Animation Studio called `visit()`, which closed a clean helper draft. The drawing target then referred to a discarded object. The layer picker also treated a whole picture variation as an added layer, so the original character could remain visible. Preparing another moving part cleared the guide's pivot and connection dictionaries.

Whole-pose requests now point to an animation project, movement, picture, and artwork revision. Changing workspaces, watching playback, and selecting another picture preserve the original destination. A change to timeline contents or an unavailable project requires an explicit new destination. Local drawing tools still validate their layer and selected pixels. The default pose destination inserts a complete picture. A confirmed replacement clears only the chosen picture's previous content. The position preview can overlay the earlier artwork for comparison, and the retained picture opens selected on the timeline.

The part guide now preserves named layers, earlier turning points, and connections when another piece is separated. It tracks part identity across changing layer order. Undo and redo restore specific preparation changes. The larger workspace has fit, actual pixels, zoom, pan, box and freehand marking, touching-color selection, visibility, point labels, and optional connection lines. The local starting motion moves the chosen parts according to its controls. A local description names the idea. The separate AI option sends a description only after approval.

## Complete movements and image detail

Animation Studio offers three paths: complete AI movement, local moving parts, and manually drawn pictures. The AI form starts with a description, an optional still reference, a named view, requested picture count and timing, style, artistic detail, and a fixed-camera instruction. The returned GIF stays in Creation History. Its actual pictures become editable layers in Animation Studio. A review can make a small copy with one shared crop, optional palette reduction or a protected color, and background cleanup. Users can also import an existing GIF. **AI and GIF → Make a smaller sprite copy** applies the same local processing to a selected movement and keeps the original project available.

OpenAI documents GPT Image 2.6 Sunburst and Flare for GIF preview through `/v1/images/generations` and `/v1/images/edits`, with access required for the selected project and model. The app requests one animation with 2–16 pictures and a 20–2,000 ms delay rounded to 10 ms. It defaults to automatic GIF sizing when opening the animation form. Custom GIF sizes use the studio's 24 Mi-pixel request budget and the published grid requirements, with model-side pixel limits enforced by OpenAI. The documentation does not publish a numeric per-request GIF pixel ceiling. Still generation follows the published 16-pixel grid, 3,840 edge limit, 1:3–3:1 aspect ratio and 655,360–8,294,400 pixel range. A 32-pixel finished sprite is made locally from the image or animation the provider returned. [OpenAI image generation guide](https://developers.openai.com/api/docs/guides/image-generation) · [Generate endpoint](https://developers.openai.com/api/reference/resources/images/methods/generate) · [Edit endpoint](https://developers.openai.com/api/reference/python/resources/images/methods/edit)

Artistic detail, style, rendering quality, generation size, finished dimensions, intended display notes, and planning effort are independent. The official model pages list identical token rates for the two models and describe Flare as suited to fast iteration. Actual latency and token use can differ. The approval window distinguishes estimated output, an estimated description input, unknown picture-input cost, the local reservation, and actual account billing. GIF planning uses a per-picture still-image estimate across the requested count. The estimate is a planning amount because exact GIF pricing and output token use were unobservable in simulation. The preview carries no automatic model substitution or paid retry. [Sunburst rates](https://developers.openai.com/api/docs/models/gpt-image-2.6-sunburst) · [Flare rates](https://developers.openai.com/api/docs/models/gpt-image-2.6-flare)

## Verification

The Windows checks are developer walkthroughs at 1,440 × 900 and 980 × 685. The nonprivate character and lantern fixtures are original demonstration art. Online responses use a labeled simulated transport. The owner previously confirmed live OpenAI still-image generation and reference-based pose generation on their project. Direct GIF access and quality on that project remain unverified. The tests never use the owner's API credits.

- The 13 existing suites passed 1,261 checks. The new suite passed 72 headless checks and 77 checks at each of two sizes using the extracted Desktop ZIP. The compact package also passed 16 conversion checks on the 793 × 426 reference map. All reported zero failures.
- A real SD1.5 regression ran 21 checks with zero failures. It made a 512 × 512 picture in 24.73 seconds on the AMD Radeon RX 6600 via Vulkan0. This run used the existing local runtime and model. The studio tracked 106.9 MiB peak allocations for that test, separate from the model process. The latest measured source run of the compact animation suite tracked 114.3 MiB. The release build's allocation counter is unavailable.

| Workflow | Evidence |
| --- | --- |
| Reference-based character and small output | Verified the image-edit request, custom 816 × 816 size, chosen style, detail, and Flare selection. Made an editable 64 × 128 result from existing pixels. Invalid 64 × 128 provider dimensions were rejected before sending. |
| Movable parts and pose recovery | Separated and connected five named parts. Earlier turning points survived later splits, undo and redo. Tested the former clean draft failure, navigated while a new request kept its original destination, then inserted one whole pose. A genuine edit forced explicit reconfirmation, and History reused the result without charging again. |
| Complete GIF movement | Verified both endpoint forms and a preview-access rejection without fallback. A GIF request for seven pictures returned four. Their timing, transparency, partial graphic updates, disposal, and finite looping were preserved. Image hashes for all four composited pictures matched independent Pillow decoding. |
| Editable import and local finishing | Reviewed a shared 32 × 32 crop and palette, played the result, edited a picture, saved and reopened the project, and exported an animated PNG. The original GIF remained independently available. |
| Cost and credentials | Verified zero allowance, canceled approval, independent request approval, recovery without another request, and the existing Windows DPAPI check with a synthetic value. |

Selected captures show [reference creation](screenshots/v2-animation-workflows/01-reference-character.jpg), [compact part preparation](screenshots/v2-animation-workflows/02-large-piece-preparation.jpg), [whole-pose acceptance](screenshots/v2-animation-workflows/03-dedicated-pose.jpg), [compact GIF review](screenshots/v2-animation-workflows/04-returned-animation.jpg), and the [editable timeline](screenshots/v2-animation-workflows/05-editable-timeline.jpg). The [lantern fixture and editable example](../examples/v1.3-animation/) are separate from personal artwork.

## Limits and implementation decisions

- GIF pixels are either clear or solid. A returned background can be removed locally, and PNG output can retain partial opacity added in the editor. Large GIFs are bounded by file, picture-count, and total decoded pixel limits. A missing or zero GIF delay uses a 10 ms minimum for measured playback. Very long manual delays are rounded to the nearest 10 ms when needed to fit animated PNG delay fields.
- The GIF decoder is original GDScript based on the GIF87a/GIF89a format. It introduces no third-party decoder dependency. Imported GIFs contain editable picture layers. Their flattened frames cannot supply hidden body layers. **Make a smaller sprite copy** works from rendered current movement pictures and retains the detailed editable original. [GIF89a specification](https://www.w3.org/Graphics/GIF/spec-gif89a.txt)
- AI cannot guarantee the same proportions and materials in every picture. The fixed-camera option is an instruction to the provider. Alignment guides, the previous-picture overlay, and individual frame edits let the artist correct variations.
- If the connection ends before artwork arrives, the studio has no returned image to recover and the provider may still bill. The studio retains and reopens artwork that it has already received. A local storage failure leaves the currently displayed result available for saving.
- The compact layout, local request limits, example artwork, and shared-crop approach are implementation choices. Separate independent beginner testing and a live OpenAI GIF request remain outside this verification.

## Reproduce the checks

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
foreach ($suite in @('pass_1','pass_2','pass_3','pass_4','pass_4b','pass_5','pass_6','pass_7','pass_8','pass_9','pass_10','v2_picture_conversion','v2_learning_and_sprites','v2_animation_workflows')) {
    & $godot --headless --path . --script "res://tests/$suite.gd"
}
& $godot --path . --resolution 1440x900 --script res://tests/v2_animation_workflows.gd
& $godot --path . --resolution 980x685 --script res://tests/v2_animation_workflows.gd
$models = (Resolve-Path 'build/offline-ai-validation/store').Path
& $godot --headless --path . --script res://tests/pass_4b.gd -- --real --model sd15 --one-picture --model-dir $models
& '.\tools\build_windows.ps1'
```

Use the same walkthrough against the extracted `Pixel Art Studio.exe` with `--script <absolute path to tests/v2_animation_workflows.gd> -- --fixture <absolute path to tests/fixtures/v13-signal-lantern.gif> --receipt <absolute test folder>`. The tests use an isolated local artwork home.

## Windows package receipt

| Field | Verified value |
| --- | --- |
| Product version | 1.3.0 |
| Desktop ZIP | `C:\Users\birev\OneDrive\Desktop\Pixel Art Studio 1.3.0 - Portable.zip` |
| Size | 35,797,519 bytes |
| SHA-256 | `DF84EDD1C893BCC500EE97EF6EF2BFFD499ACAEFDAE32514A3D3C65E52A6698C` |
| Contents | Pixel Art Studio.exe, Pixel Art Studio.pck, Start here.md, Godot license and notices |

The exact Desktop ZIP matched the repository build output. The extracted EXE launched its normal startup scene in Windows, and the two walkthroughs used that extracted copy. The archive keeps credentials, model files, personal artwork, and user preferences in separate locations.
