# Pixel Art Studio development instructions

## Long-term product direction

- Build toward a standalone 2D artwork and animation production studio. Support original artwork, reusable characters, creatures, equipment, environments, objects, effects, interfaces, animations, and complete animated productions. Serve games, websites, tabletop applications, animated stories and films, education, and other creative work.
- Keep creative workflows independent of any particular game engine, website, commercial AI provider, or other Serrian Tide application.

## Who the studio is for

- Design for people who have never drawn, programmed, or used a graphics editor. The studio must work for people who consider themselves to have no artistic talent.
- Use everyday language in navigation, controls, tooltips, dialogs, errors, and help. Explain specialist terms when they help the user. Keep internal identifiers and technical diagnostics out of everyday workflows.
- When an operation fails, explain what happened, why it happened when known, and what the user can do next.
- Support guided creation, assisted creation, and precise manual editing. Give experienced artists direct access to manual controls. Use visual choices and live previews where they help, and keep assistance optional.
- Support sophisticated artwork and animation without requiring programming knowledge. Offer manual work, guided assistance, local automation, and optional AI. Paid AI is optional for ordinary drawing, editing, and animation.
- Advertise features as available only after implementation and verification. Clearly identify demonstrations and future functionality.
- Keep relevant optional help available in every workspace. Explain what the controls do, when they help, and how to use them. Teach artistic techniques with practical exercises that use the real tools and preserve existing work.
- Let learners choose the pace, subject, and lesson order. Keep manual artwork creation and requested help available with automatic guidance disabled. Keep safety warnings, billing approvals, and destructive-action confirmations active.
- Keep Academy progress and notes local. Save creative checklists with their relevant editable artwork or project. Record checkable observations separately from the artist's judgments. Keep personal learning records and account credentials out of portable artwork packages.
- Pixel Art Studio is a general-purpose artwork application specializing in pixel art. Support any subject, purpose, proportion, or style the user can describe. Presets, existing artwork, and guided questions are optional starting points. Make sophisticated work easier to create and keep precise manual editing available.
- Help users accomplish creative tasks with editable plans, practical questions, and previews. Let them bypass guidance and keep advanced controls within reach. Every supported creation method must lead to editable artwork.
- Original Character starts with an empty drawing and gives users control of the shapes and pixels they make. Fashion Studio dresses and equips characters using available artwork. Create Artwork supports general-purpose description, reference, and picture workflows.

## Project boundaries

- The ten completed V1 passes established the working standalone prototype. Base further refinements on owner testing and separate authorization for each pass. Treat roadmap items as proposals until individually authorized, implemented, and verified.
- Keep Pixel Art Studio a standalone Godot 4 and GDScript desktop application with the Compatibility renderer. Preserve local operation and independence from the Serrian Tide website, Atlas, and RPG Creator.
- Preserve editable artwork separately from exported images. Protect imported originals, warn before discarding unsaved work, and ask before destructive actions.
- Treat demonstration artwork as temporary. Permanent character proportions, artwork standards, animation specifications, and equipment rules require owner approval.
- Develop and publish on `main`. Complete all authorized work without pausing for routine implementation decisions. Verification checkpoints require a pause only when the owner explicitly reserves approval. Stop at the end of the authorized pass or at an explicit review boundary before starting another pass.
- Preserve original pictures, artwork layers, and editable project files throughout previews and failed operations. Ask before destructive changes, and use Undo or a separate editable copy to make experimentation safe.
- Keep reusable artwork portable and suitable for any subject. Existing placements own their editable pixels. Reusable source updates need an explicit preview and approval before replacing a placed copy. Keep attachment, fit, and intended-size notes optional.
- Keep animation suitable for any subject. Separate editable pictures, optional important poses, viewing directions, and playback or export settings. Preserve independent artwork and keep previews, guides, and other comparison images out of finished exports.
- Store portable animations with the artwork they need. Keep source projects, frame edits, reusable pieces, and AI requests independent. Check large previews, sheet sizes, frame counts, and resource use before advertising them.
- Keep specialized studios connected to the shared drawing, reusable artwork, AI, and animation tools. Guide users through a creative task and allow them to start with any subject, proportions, view, or style.
- Reuse the shared artwork, editing, library, reference, animation, and export systems across specialized studios. Keep source artwork independently editable and separate from placed, transformed, animated, and exported copies. Source revisions require explicit approval before they affect completed artwork or animation.
- Keep terrain tests temporary and keep independently editable sections separate from their arrangement. Distinguish tile sizes, artwork sizes, overview positions, intended size, display sizes, and finished exports. Report missing transitions and uncovered or overlapping artwork honestly.
- Store the layers, references, test arrangements, and resize regions needed to reopen a collection independently. Preview wraparound joins, connections, and interface sizes before users export copies. Preserve the 4,096-pixel drawing limit and measure the cost of new operations.
- Keep library organization separate from editable pixels. Projects and collections can link to the same artwork. Make separate files for independent variations and approved restores.
- Preview names, sizes, warnings, and conflicts before export. Treat project preferences as suggestions. Verify engine-specific output in an independent consumer and describe any generic companions accurately.
- Keep artwork transfers and backups local and independently verifiable. Check file types, paths, sizes, and checksums before restoring. Keep account data, AI packages, and hardware settings out of artwork packages.

## Online and offline artwork assistance

- Keep the generation and editing interface provider-independent. Share the editor, reference and selection tools, previews, history, and save and export behavior. Show each provider's verified capabilities and limitations.
- Keep ordinary drawing available offline. Give users an explicit online or offline choice. Obtain confirmation before any upload or chargeable request. Keep API keys out of saved artwork, history, logs, and Git. Respect the local spending allowance and ask again before any chargeable retry. Offline generation never switches to a paid provider automatically.
- Use the owner's AI credits only with separate authorization. Keep personal artwork, credentials, application data, preferences, AI history, and installed models outside developer verification.
- Keep returned paid artwork, including an original animation file, independently recoverable when a preview or edit fails. Record available usage data and the intended destination locally. Reopening a result or choosing a new destination uses the existing artwork.
- Use verified runtime and model sources, validate downloads, document licensing, and store runtimes and weights outside Git. Test offline models with external network access disabled before advertising them. Label simulated responses in tests and reports.
- Check hardware and storage on the computer running the studio. Keep artwork files portable across installations, keep machine-specific model settings separate, and report accelerator support according to actual tests.
- Keep one secure credential and spending allowance per provider and server configuration as appropriate. Credential format checks do not establish authenticated access. Use documented operations and keep billable generation behind explicit user approval.
- Maintain versioned movement templates and conditional instructions. Show the actual submitted text. Allow edits and avoid adding instructions that contradict the chosen direction, anatomy, art style, or playback.

## Artwork dimensions

- Preserve artwork quality beyond low-resolution retro graphics. Let users choose widths and heights independently of the kind of artwork they are making.
- The supported drawing range is 1 through 4,096 pixels per side, with independent width and height and 2,048 and 4,096 square presets alongside the existing choices. Keep artwork dimensions and available operations aligned with verified resource limits.
- Preserve clear pixel edges, transparency, and editable layers. Manage memory for layered artwork and undo history while keeping ordinary projects responsive.
- Keep changing the view, scaling drawn pixels, changing the space around artwork, and choosing the size of an exported copy distinct. Keep both actual artistic detail and intended size inside a game independent of those settings. See the [development roadmap](docs/development-roadmap.md).
- Give artistic detail, rendering quality, AI generation dimensions, and finished editable dimensions separate controls and explanations. Explain when a smaller finished sprite is made from the provider output by local processing.
- Local picture conversion starts at the source detail and colors. Keep working detail, finished dimensions, and viewing scale explicit. Compare at matching scale and block outdated previews from being accepted. Preserve the imported picture through conversion, history, placement, and variation.

## Verification and publication

- Use the verification commands in [README.md](README.md). For user-facing changes, smoke-test the actual desktop workflow where the environment permits. Report the commands run and their observed results.
- Keep source, Godot project files, demonstration artwork sources, tests, documentation, and completion reports in the repository. Keep credentials, API keys, engine downloads, caches, build output, and test-generated artwork out of Git.
- For Windows release refinements, verify the exact extracted portable package and place the requested ZIP directly on the owner's Windows Desktop. Record the location, size, and SHA-256.
- Run every developer walkthrough and automated test with its own artwork home. Keep developer, automated test, Academy practice, and normal user locations separate. Inventory and back up identified index records before cleanup. Preserve uncertain entries and the artwork files behind removed links.
- The standard source launcher and the portable executable use the same default personal profile. Run provider regression tests and portable upgrade tests with synthetic artwork, synthetic credentials, and explicitly simulated responses.
- Distinguish simulated results from genuine provider verification. Report observed results, limitations, deviations, and implementation decisions. Support claims about artistic quality and beginner usability with human evaluation alongside automated checks.

## Game-ready sprites and movements

- Keep an approved character independently editable. Generated changes and movement pictures use a copy of that reference. Preserve the source artwork and keep local finishing reversible through previews and separate editable copies.
- Preserve chosen finished dimensions throughout a workflow unless the user deliberately changes them. Keep the size of the visible character, the artwork canvas, the AI request, and the exported copy independent.
- Plan complete actions with editable stages. Label pixel measurements as observations and leave identity, artistic consistency, and movement quality to the user's review.
- Keep local finishing, playback, repair, and export independent of AI credits. Every online request requires explicit approval. Preserve optional contextual help in every workspace and use everyday language in new controls.
- Keep the Windows program files separate from personal artwork, local libraries, recovery files, preferences, and optional AI models. Verify updates and destructive or network-dependent workflows using isolated test data.
- After completing a refinement, put the verified portable Windows ZIP on the owner's Desktop as `Pixel Art Studio <version> - Portable.zip`. Verify the file and the extracted application, and record the exact location, size, and SHA-256.
- Keep the [V1 requirements inventory](docs/v1-requirements.md) and [beginner guide](docs/beginner-guide.md) aligned with verified workflows.
- Make it easy to find saved drawings, character projects, and animations. Preserve approved artwork independently. Keep timeline corrections reversible and keep scale, canvas, and origin explicit across directions and movements.
- Store character preparation and approved viewing references inside the existing editable formats. Preserve the approved snapshot when its original changes. Keep finished exports consistent about excluding disabled pictures, preserving authored playback, and allowing explicit overrides.

## Production artwork acceptance

- Apply these requirements to every future character, clothing, equipment, posing and animation pass. Reserve simple practice characters, shapes and solid fills for technical regressions. Base visual evidence on detailed original or appropriately licensed pixel artwork suitable for commercial use. Record provenance. Use only authorized sources and obtain separate approval for paid AI.
- Include masculine and feminine adults with varied builds, natural proportions and contours, several skin tones, expressive faces, distinct fingers where resolution permits, detailed hairstyles, highlights and shadows, fabric folds, armor, equipment, asymmetric details and overlapping parts. Test a flattened picture and independently constructed layers with complete overlapping ends.
- Test 64 × 128, 128 × 256, 256 × 512, 512 × 1024 and 1024 × 1024 artwork. Use higher-detail originals or render at the target detail. Enlarging a small sprite demonstrates viewing scale only.
- Inspect arm lifts and returns, waving, walking, running, crouching, sitting, elbow and knee bends, holding equipment and head turns at actual size and enlarged. Check shading, contours, outlines, fabric, proportions and identity across the action. Compare equivalent poses of the same character in rigid, smooth, improved and independently overlapping layers and in the existing 3D renderer where applicable. Describe which approach looks best, why, and the visible failures.
- Supply resting originals, individual prepared layers, skeleton placements, matched comparisons, enlarged joints, complete animation previews and transparent sheets. Keep generated artwork in a separate owner review package outside Git. Publish selected screenshots and a report. Distinguish measured results from visual observations and owner acceptance. Automated assertions and connected movement alone cannot establish natural or production-quality art.

## Future production architecture

- When authorized, evaluate configurable project profiles for style, detail, relative scale, views, movements, ground alignment, origins, attachment points, body families, anatomy, equipment behavior, and exports. Keep dimensions, proportions, frame counts, equipment slots, and movement lists configurable. Support arbitrary subjects and custom anatomy. Evaluate fit and motion for each equipment type and artwork representation, including flattened AI-generated frames.
- Evaluate both frame-by-frame and independently movable artwork in the existing Godot application. Keep a reusable movement clip distinct from a scene that arranges several independently editable assets and clips. Retain Godot and the working creative systems unless a later authorized architectural review establishes a compelling reason to change them. Evaluate alternatives before choosing any new storage format, animation engine, or major dependency.
- Treat current animation limits as working safeguards. Preserve compatibility with saved editable artwork and animation projects. Require measured performance and data-safety evidence across representative Windows hardware before changing or advertising higher capacities. See the [development roadmap](docs/development-roadmap.md).
