# Pixel Art Studio development instructions

## Who the studio is for

- Design for people with no drawing experience, programming experience, or familiarity with graphics editors. Preserve direct access and precise controls for experienced pixel artists.
- Use everyday language in navigation, controls, tooltips, dialogs, errors, and help. Explain specialist terms when they help the user. Keep internal identifiers and technical diagnostics out of everyday workflows.
- When an operation fails, explain what happened, why it happened when known, and what the user can do next.
- Use visual choices and live previews where they make creation easier to understand. Keep help optional. Clearly identify demonstration and future functionality.

## Project boundaries

- Keep Pixel Art Studio a standalone Godot 4 and GDScript desktop application with the Compatibility renderer. Preserve local operation and independence from the Serrian Tide website, Atlas, and RPG Creator.
- Preserve editable artwork separately from exported images. Protect imported originals, warn before discarding unsaved work, and ask before destructive actions.
- Treat demonstration artwork as temporary. Permanent character proportions, artwork standards, animation specifications, and equipment rules require owner approval.
- Work on `main`. Complete the authorized pass and stop at its review boundary before starting another pass.

## Verification and publication

- Use the verification commands in [README.md](README.md). For user-facing changes, smoke-test the actual desktop workflow where the environment permits. Report the commands run and their observed results.
- Keep source, Godot project files, demonstration artwork sources, tests, documentation, and completion reports in the repository. Keep credentials, API keys, engine downloads, caches, build output, and test-generated artwork out of Git.
