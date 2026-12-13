# Offline picture models · 1.8.1

Developer review, December 12, 2026. This is the offline AI section of the [completion report](v181-preparation-completion.md). License summaries help choose a tool. They cannot clear rights to an individual image or guarantee copyright protection.

## What to choose

Open **Create Artwork → Offline AI**. **Check this computer** reads memory, graphics and free space. Choose the model, review the license and the separate download, then make a test picture. A graphics card was much faster here. The computer processor also worked for the smaller model. No chargeable service was used. Choosing a model has no effect on the subjects or styles you can draw manually.

- **Stable Diffusion 1.5** was the quickest for rough ideas. It missed details and directions. Start here if your graphics memory is limited.
- **Stable Diffusion XL** gave more detail in a boot and a clothed figure study. Allow more time and check hands, the number of figures and the background.
- **For a precise repair**, try nearby colors or a pattern first. Both models take one picture and change the whole image. The guide restricts what comes back to the selected pixels. A color mismatch can still be obvious. Neither can restore a hidden arm with known accuracy, guarantee an exact palette or create independent layers automatically.

## Inventory and rights

Both choices below were present and operational in the isolated developer installation. The normal Windows profile had no studio offline model directory at inspection. The standard ZIP contains neither generator, model weights nor an installation in the owner's profile. Models, processing files and settings stay separate from artwork. No assumption is made about unrelated software or custom stores elsewhere on the computer. External or owner-configured servers are outside this verified inventory.

| Studio choice | Verified files and sizes | Dimensions offered, pixels | Studio memory checks |
| --- | --- | --- | --- |
| [Stable Diffusion 1.5](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-v1-5) | `v1-5-pruned-emaonly.safetensors`, 4,265,146,304 bytes | **512 × 512**, 640 × 448, 448 × 640 | 12 GiB system, 4 GiB free, 4 GiB dedicated for graphics |
| [SDXL Base 1.0](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0) · [compact Q4_0 build](https://huggingface.co/kostakoff/stable-diffusion-xl-base-1.0-GGUF) | `sd_xl_base_1.0_0_Q4_0.gguf`, 2,709,379,488 bytes | **1024 × 1024**, 1152 × 896, 896 × 1152 | 16 GiB system, 7 GiB free, 7 GiB dedicated for graphics |

Bold sizes ran in this review. Working and export dimensions are separate. The setup thresholds are recommendations enforced when the corresponding data is available. These are not measured minimums. The compact model saves disk space. XL still needs more working resources. Leave room for temporary downloads, unpacking, history and outputs.

The verified [stable-diffusion.cpp Windows release](https://github.com/leejet/stable-diffusion.cpp/releases/tag/master-1203-da1c031) was present for Vulkan graphics (32,527,297 bytes downloaded, 92,370,138 installed) and CPU (20,493,419 downloaded, 51,122,394 installed). The publisher's MIT license and component notices accompany the separate processing files. Package checks used SHA-256 for both model files and archives and compared installed executable and DLL bytes with their archives. See the [pinned catalog](../src/offline_catalog.gd) and [probe](../tests/v181_model_probe.py). The pose reader shipped with the app is a separate CPU landmark detector with [its own notices](anatomy-licenses.md). It cannot generate artwork.

### Commercial artwork and sharing

- **1.5** uses [CreativeML Open RAIL-M](https://raw.githubusercontent.com/CompVis/stable-diffusion/main/LICENSE). **XL** uses [CreativeML Open RAIL++-M](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/main/LICENSE.md). The compact converter declares the inherited XL license. Each permits commercial use subject to its restrictions and leaves responsibility for output with the user. No separate revenue ceiling appears in these two licenses.
- Sharing or hosting either model or a derivative entails license, notice and change-marking obligations and enforceable downstream use restrictions. Keep applicable attributions and convey the restrictions to each recipient. Distributing a finished illustration is different from distributing a model. A license to weights gives no blanket rights to a likeness, reference, trademark, artwork or training data.
- Both Attachment A lists restrict illegal use, harm to minors, harmful falsehoods or personal data, harassment, discrimination, exploitation, consequential automated decisions, medical advice and certain justice or enforcement uses. The [1.5 model card](https://huggingface.co/stable-diffusion-v1-5/stable-diffusion-v1-5#misuse-malicious-use-and-out-of-scope-use) also cautions against nonconsensual sexual content and impersonation. Review [Stability's current use policy](https://stability.ai/use-policy) for its technology, including self-hosting. It prohibits sexually explicit material and nonconsensual intimate imagery, among other harms. Keep applicable safeguards and consent requirements. The policy is separate from the older weight licenses.
- An ordinary nonsexual adult art study and explicit sexual content are distinct. The reviewed RAIL attachments do not expressly prohibit every nonsexual artistic nude. That omission alone cannot establish permission in every context or reliable generation. Figure tests used clothed fictional adults. No nude outputs were tested or certified. No policy controls, rejected requests or model choices were routed around.

## Real measurements

Windows x64, Ryzen 5 5600G, 31.37 GiB usable RAM, Radeon RX 6600 (7.98 GiB reported dedicated) and integrated Radeon Graphics (512 MiB reported dedicated plus shared memory). Each direct job ran under a fresh zero-capability Windows AppContainer with external network access disabled. The log identified Vulkan device 0 as the RX 6600 and device 1 as integrated. The separate processor run used six threads. These were single observations on a working development computer. They include startup and model loading. CPU and integrated runs used the lighter model only.

| Job | 1.5 seconds / peak process MiB | XL seconds / peak process MiB |
| --- | --- | --- |
| Courier, dedicated graphics | 13.59 / 1,129.5 | 58.96 / 508.8 |
| Change the courier's jacket and scarf using that output as input | 11.17 / 1,142.0 | 45.70 / 509.6 |
| Boot, dedicated graphics | 13.16 / 1,214.5 | 59.81 / 485.9 |
| Clothed dancer, dedicated graphics | 13.06 / 1,213.8 | 72.49 / 509.3 |
| Gloved hand and forearm, dedicated graphics | 14.11 / 1,215.3 | 59.04 / 487.1 |
| Courier, integrated graphics | 59.13 / 3,265.0 | Untested |
| Courier, CPU | 142.95 / 2,790.2 | Untested |

Process working set excludes most device allocations. The graphics logs reported diffusion parameter and compute buffers of 2,155.33 and 1,114.80 MB for 1.5, and 1,849.31 and 983.97 MB for XL. They are phase-specific figures. Total peak graphics memory was not measured. On the processor, 1.5 reported 2,155.33 MB of diffusion parameters and 246.14 MB of computation buffers. Integrated testing explicitly selected device 1 in the verification tool. Setup can decline an integrated-only computer with too little reported dedicated memory. The normal app prefers a suitable dedicated adapter. There is no promise of acceleration for every integrated device.

Use the exact [real probe](../tests/v181_model_probe.py) with the isolated store, packages, CPU store and runtime layout from the [original offline verification](pass-4b-completion.md). Check adapter numbering before interpreting results. The tests used 12 steps, Euler ancestral, seed 841991, guidance 7, and reference strength 0.55. XL used the studio's tiled decoder and graphics settings. The existing quality choices offer 12, 20 or 28 steps. No other qualities were timed here.

```powershell
python -B tests/v181_model_probe.py sd15-vulkan0-person sd15-vulkan0-edit sdxl-vulkan0-person sdxl-vulkan0-edit sd15-vulkan1-person sd15-cpu-person
python -B tests/v181_model_probe.py sd15-vulkan0-part sdxl-vulkan0-part sd15-vulkan0-study sdxl-vulkan0-study
python -B tests/v181_model_probe.py sd15-vulkan0-hand sdxl-vulkan0-hand
```

## Workflow verification

The extracted app at 980 × 685 ran [v181_local.gd](../tests/v181_local.gd) twice, once per selected offline model. Both passed 16 checks, including real provider submission, preview, local history, return, independent layers, preserved source, saving, reopening, posing, PNG output and an empty spending ledger. The local test uses the developer store, a separate work directory and the shared studio provider. The desktop run used the ordinary Windows session. A second independent run launched the matching EXE and PCK headlessly inside a zero-capability AppContainer, with the developer packages read-only. Both models again passed 16 checks and exited with code 0. 1.5 took 12.653 s to create and 8.744 s to edit, with 24.57 s for the whole suite. XL took 59.286 s and 43.810 s respectively, with 105.56 s for the suite. These checks used the installed runtime without a network connection. See the [local boot preview](screenshots/v181-preparation/10-offline-boot.png) and [XL reference preview](screenshots/v181-preparation/11-offline-repair.png).

| Real packaged workflow | 1.5 | XL |
| --- | --- | --- |
| Generate a boot from text and prepare a 128 × 128 drawing | 11.281 s | 57.542 s |
| Edit one 100 × 124 courier reference and return only a marked chest area | 8.998 s | 43.390 s |

The boot went into an independent foot layer and the equipment preparation routine. The edited chest returned as a patch behind the underlying layer. The return preview does not supply a native model mask, an alpha cutout, multiple references, persistent character identity or a guarantee of consistent perspective. Adjust placement or erase the background before fitting. Complete clothing follows the existing fitting checks. Other fitting and walking tests used hand-authored pieces. The separate online return test was simulated. Every online submission still uses its provider's controls and requires approval.

### Visual observations from genuine local outputs

These are a developer review of the actual images. No independent artist or novice has graded them.

| Task | Stable Diffusion 1.5 | Stable Diffusion XL |
| --- | --- | --- |
| Pixel courier | Simple front-facing red figure despite a side-view instruction. Integrated and CPU runs varied in small details. | Two figures instead of one, coarse faces and block colors. No reusable layer structure. |
| Reference edit | Similar outline but facial and jacket details drifted. | Preserved much of the two-figure arrangement. Neither model reliably made the requested blue jacket and yellow scarf. |
| Gloved hand | Rendered a leather glove with speckles in a photographic style. | A blocky turquoise hand with a red cuff. Neither produced the specified brown glove, teal cuff and dependable anatomical fit. |
| Boot | Readable silhouette with a noisy texture and dark background. | More legible buckles and shading, with a shadow and solid background. |
| Clothed figure | Two figures with cropped extremities. | One leg-balancing pose, credible overall silhouette, uncertain hands, feet and colors. |
| Chest repair | The prepared piece could be saved and used on later poses. | The reference changed in scale, framing and background. Both need visual comparison on the actual layer. |

## Additional models and conditional installation

**No extra model was installed, integrated or offered as a verified choice.** The conditional authorization covers a commercially usable model meeting all four capabilities together. None of these exact releases established that combination for this local workflow. This is a documented suitability decision. No further owner approval was needed to run the existing models. It is possible for a different machine or future release to change the assessment. No performance or quality numbers below are simulated.

1. **First candidate for a separate trial** · [FLUX.2 klein 4B, distilled](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) combines text generation and multi-reference editing. It is the strongest documented functional match for consistent people, outfit changes and repair by reference. The publisher cites roughly 13 GB graphics memory. This card reports about 8 GiB. CPU offload is documented, with no verified time here. The [published component tree](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B/tree/main) is 23.7 GB including alternatives. It requires a different component layout from either single-file studio entry. Evidence for detailed pixel control, reliable isolated anatomy and nonsexual adult nude studies together was insufficient. The [exact 4B license](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B/blob/main/LICENSE.md) is Apache 2.0. Commercial use and redistribution are permitted under its conditions below. BFL's [usage policy](https://bfl.ai/legal/usage-policy) claims scope beyond its hosted service, including modified models. It addresses consent for realistic intimate depictions, minors, unlawful imagery, deception, impersonation, rights, discrimination, privacy, provenance and safety measures. Preserve those terms. Do not extrapolate 4B terms to a different checkpoint.
2. **Second candidate for reference work** · [Qwen-Image-Edit-2509](https://huggingface.co/Qwen/Qwen-Image-Edit-2509) documents consistency improvements and multi-image changes involving people or products. This could help with outfit, pose and accessory revisions. It is a separate editing pipeline from [Qwen-Image](https://huggingface.co/Qwen/Qwen-Image). The publisher lists [57.7 GB in the repository](https://huggingface.co/Qwen/Qwen-Image-Edit-2509/tree/main), including [40.9 GB in transformer shards](https://huggingface.co/Qwen/Qwen-Image-Edit-2509/tree/main/transformer). The official edit card declares Apache 2.0. No separate local content grant or model-specific acceptable-use document was identified in that release. The reviewed documentation did not establish standalone generation, consistent detailed pixel work, figure-study scope or feasible local execution as a single studio model.
3. **Specialized style trial only** · [nerijs/pixel-art-xl](https://huggingface.co/nerijs/pixel-art-xl) is a small style adapter for XL. Its [metadata](https://huggingface.co/nerijs/pixel-art-xl/blob/main/README.md) specifies CreativeML Open RAIL-M. Treat both the adapter's RAIL-M and XL's RAIL++-M obligations above as applicable. Neither a commercial exemption nor a special content exception follows from adding it. Its own example needs a base pipeline. It does not provide an independent editor, reliable anatomy, identity preservation or hidden-part generation. No compatibility claim for the installed compact build.
4. **Defer** · [Stable Diffusion 3.5 Medium](https://huggingface.co/stabilityai/stable-diffusion-3.5-medium) targets general image generation. Its card does not establish controlled masked repairs, reference consistency and exact pixel placement for this use. The [release agreement](https://huggingface.co/stabilityai/stable-diffusion-3.5-medium/blob/main/LICENSE.md) and [current commercial terms](https://stability.ai/community-license-agreement) require registration for commercial use. The advertised free commercial tier is below US $1 million annual revenue including affiliates. The text terminates the grant above that threshold. Verify eligibility at the boundary and arrange appropriate licensing before relying on it. Redistribution or a product using the materials entails the agreement, required notice file, change notices and prominent Stability attribution. Review restrictions on training other foundational models and the [acceptable-use policy](https://stability.ai/use-policy), including explicit content, privacy, minors, misuse and harm. Commercial eligibility for the owner was not assumed.

[Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0) allows commercial use, modification and redistribution. Provide the license, identify modifications, retain applicable notices and include relevant NOTICE attribution where supplied. Patent conditions apply. No trademark license or independent clearance of output or third-party inputs follows. Its text contains no genre restriction. Additional applicable terms and rights still matter. Verify the exact downstream components, their licenses and any separate service terms before distribution.

**Owner decisions remaining** · Decide whether the observed output quality and time suit production. The existing optional downloads remain under the user's control. A candidate-specific exploratory installation that falls short of the conditional criteria would need separate scope. Commercial users should confirm their rights to references and the applicable license when publishing. No service keys, personal images or new paid requests were used.
