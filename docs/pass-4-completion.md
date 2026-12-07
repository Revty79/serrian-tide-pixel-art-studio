# Pass 4 completion report

Verified December 7, 2026 on Windows using Godot 4.5.2 and the Compatibility renderer on an AMD Radeon RX 6600.

## Delivered

- **Create Artwork** is available from Welcome and the drawing editor. It accepts descriptions of any subject. An optional question guide builds an editable description from free answers and examples. The user can also specify style, detail, angle, lighting, colors, background, intended use, quality, and dimensions.
- The shared provider interface supports description-based artwork, photo reinterpretation, whole-image changes, selected-area changes, variations, and reference pictures where the provider supports those operations. Pass 4 connects the optional OpenAI provider. The Windows offline runtime has a separately authorized Pass 4B verification milestone.
- Local conversion imports a PNG or JPEG, reduces pixel detail and optionally the number of colors, keeps alpha values where present, and scales with nearest-neighbor sampling. Both the local and AI workflows compare previews before acceptance. They preserve the user's original artwork.
- The selection tool marks a rectangle. The protected preview restores the original pixels outside it. Adding a protected patch to an unchanged drawing clears only the selected rectangle in the visible layers, adds an editable picture layer, and records the operation in Undo. A new drawing remains available if the original has changed or there is insufficient memory for layer undo.
- Accepted results become ordinary editable artwork. The studio can open them as a new drawing or add a separate layer to the current drawing. Users can then paint, save, reopen, duplicate, resize, or export through the existing editor. Local history reopens completed pictures and descriptions without a request and deletes results with confirmation. Images reused by several entries are stored once.

## Verified workflows

The graphical test used the actual Windows studio and its renderer. Buttons and rectangle selection exercised the Godot input path. Test paths and dialog confirmations supplied repeatable file and request choices. The online suite sent seven distinct descriptions through the same request builder. They covered a fantasy character, creature, building, landscape, household object, science-fiction vehicle, and website artwork. It also exercised actual reference PNG bytes, an alpha mask, transparent acceptance, a rejected request, undo and redo, a changed-drawing conflict, a cancelled preview, reopening stored artwork, and the spending ledger.

| Desktop evidence | Capture |
| --- | --- |
| Editable description built from optional questions | [Description review](screenshots/pass-4/01-guide.jpg) |
| A NASA JPEG and its locally converted pixel artwork | [Local photo conversion](screenshots/pass-4/02-local-conversion.jpg) |
| Request approval and spending estimate with the simulation label | [Online request review](screenshots/pass-4/03-simulated-review.jpg) |
| Pixels outside a selected rectangle preserved after a simulated reply | [Protected edit preview](screenshots/pass-4/04-protected-edit.jpg) |
| Accepted picture in the regular drawing editor | [Editable drawing](screenshots/pass-4/05-editable-drawing.jpg) |
| Local history containing the photo and simulated results | [Creation history](screenshots/pass-4/06-history.jpg) |

The source photograph is Apollo 17 frame AS17-148-22727, courtesy of NASA Johnson Space Center and NASA's Scientific Visualization Studio. It is included as a public-domain test fixture. [NASA photo and credit](https://science.nasa.gov/svs/the-blue-marble-from-apollo-17-101/) · [NASA media guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/)

## Service, privacy, and spending

- The online provider uses GPT Image 2.6 Sunburst and the official HTTPS Images API. It sends one PNG result request at a time. The generation endpoint takes a description. The editing endpoint takes actual reference images and an optional PNG alpha mask for the first reference. The studio disables redirects, uses normal TLS certificate validation, and decodes bounded responses on a worker thread. It neither retrieves a URL from a response nor logs the service's error body. [Image generation guide](https://developers.openai.com/api/docs/guides/image-generation) · [Edit endpoint](https://developers.openai.com/api/reference/resources/images/methods/edit)
- The setup form masks the owner-supplied key and keeps it in process memory for the session. Connecting stores no credential on disk and sends no check request. Disconnecting or exiting removes the session key. Request settings and artwork history contain no credential field. [Production guidance](https://developers.openai.com/api/docs/guides/production-best-practices)
- Each chargeable request requires a confirmation. It lists selected pictures and reserves some of the user-defined monthly allowance before submitting. The output estimate uses the published calculator. The studio sets aside enough for an estimated 20,000 input tokens per reference or mask, plus an estimate for the description. A usable reply replaces the reservation with an estimate based on reported token counts. An ambiguous failure keeps its reservation. Actual charges remain in the OpenAI usage page. No automatic billable retry occurs, and other applications can spend independently. [Official model pricing](https://developers.openai.com/api/docs/models/gpt-image-2.6-sunburst)
- **Live status.** The implementation was exercised with simulated responses through its production request builder, response decoder, UI, and artwork engine. This development run made no live generation or editing requests and used no credits. Access to the model from the owner's project, service-side mask behavior, visual consistency, output quality, returned transparency, latency, usage, and actual charges still need a separately authorized live check. Simulation images are labeled and are test fixtures.

## Limits and implementation choices

- The editable drawing range remains 1 to 4,096 pixels per side. This online adapter offers square, landscape, and portrait generation at 1,024 × 1,024, 1,536 × 1,024, and 1,024 × 1,536. Drawing size and generation size are independent. Fit, crop, and stretch can be previewed. Enlarging artwork changes its pixel size and cannot generate new original detail.
- The initial adapter offers Draft, Standard, and Fine rendering, plus up to three reference pictures resized for upload to at most 1,536 pixels on their longest side. Reference images guide the result. Consistent parts and arbitrary equipment fitting remain future work. Protected edits use the selected rectangle and resample the reply to the source dimensions. Review the placement before accepting it.
- Local import accepts PNG and JPEG up to 4,096 pixels per side. Local conversion samples colors on a detail grid of at most 512 pixels along its longest side. It provides a simple starting result for further manual work. Hardware-memory limits from Pass 3 still apply.
- History keeps up to 80 results and 384 MiB of picture data. It asks the user to remove older results when full. History is local to this computer, including locally stored copies of input pictures. Saving an editable drawing creates a separate file outside this history.

## Test commands and observations

```powershell
$godot = '.\.tools\Godot_v4.5.2-stable_win64_console.exe'
& $godot --headless --path . --quit-after 3
foreach ($suite in 1,2,3,4) { & $godot --headless --path . --script "res://tests/pass_${suite}.gd" --quit-after 20000 }
& $godot --path . --resolution 1440x900 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
& $godot --path . --resolution 980x685 --script res://tests/pass_4.gd --quit-after 2700 -- --desktop
```

Startup exited successfully. Pass 1 passed 97 checks, Pass 2 passed 114, Pass 3 passed 65, and Pass 4 passed 92 headless checks. The Pass 4 Windows walkthrough passed 98 checks at both window sizes. Every suite reported zero failures.

After import, converting the 1,024 × 1,024 JPEG to 384 × 384, updating the preview, and recording the result took 240 ms in the headless run and 449 ms in the 1,440 × 900 desktop walkthrough. Godot reported 67.5 MiB peak tracked allocation during that walkthrough. This represents Godot's allocation counter across the test. Waiting on the online service and full Windows and GPU memory were outside this measurement. The isolated Pass 3 check saved a two-layer 4,096 × 4,096 drawing in 1,161 ms, reopened it in 259 ms, and exported it in 676 ms.
