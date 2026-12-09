# Movement prompt templates

Start in **Create Artwork → Create an animation with AI**, or choose a direction in **Character Production** and create a movement. Choose a starting idea to fill in its wording, timing, repetition, and editable stages. The [versioned source](../src/movement_templates.gd) contains the owner-supplied default wording and stages. [Prompt assembly](../src/movement_plan.gd) controls when the app attaches each instruction.

| Starting idea | Suggested pictures | Time each | Playback |
| --- | ---: | ---: | --- |
| Standing idle | 6 | 200 ms | Repeat |
| Walking | 8 | 130 ms | Repeat |
| Running | 8 | 90 ms | Repeat |
| Sprinting | 8 | 70 ms | Repeat |
| Crouching | 6 | 130 ms | Play once |
| Sneaking | 8 | 180 ms | Repeat |
| Jumping | 8 | 100 ms | Play once |
| Falling | 6 | 100 ms | Play once |
| Landing | 6 | 100 ms | Play once |
| Turning | 6 | 120 ms | Play once |
| Sitting or standing up | 6 | 150 ms | Play once |
| Attacking | 8 | 90 ms | Play once |
| Blocking or dodging | 6 | 120 or 90 ms | Play once |
| Taking damage | 6 | 100 ms | Play once |
| Casting a spell | 8 | 130 ms | Play once |
| Climbing, swimming, or flying | 8 | 150, 140, or 120 ms | Repeat |
| Death or collapse | 8 | 140 ms | Play once |
| Opening and closing | 8 | 150 ms | Repeat |
| Open or Close | 6 | 150 ms | Play once |
| Rotating | 12 | 100 ms | Repeat |
| Glowing | 8 | 140 ms | Repeat |
| Custom movement | Choose your own | Choose your own | Choose your own |

The builder places your idea first. It then adds reference or original-design guidance, art style and detail, the action and stages, timing, selected appearance details, direction, framing and positioning, requested background, and playback. A front reference used for a right-facing walk carries identity details while the direction changes to a right-facing side profile. A turn preserves camera framing while the subject changes view. A walk in place uses locomotion instructions, and a jump uses vertical movement instructions. Painted and realistic styles omit pixel-art wording. Providers that cannot deliver a requested background offer local finishing afterward.

Use **Review or edit full instructions** to inspect the result, copy it, save or reuse a custom template, restore the suggested text, or reuse previous submitted wording. If you keep a manual edit, subsequent setting changes retain it until you explicitly restore the recommended version. **History → Submitted instructions** shows the text stored with a result. Review and confirm the actual request separately when you are ready to send it.

Read the resulting pictures after generation. One preset can guide a complete action, but the returned count, timing, and gait depend on the provider and subject. Preview the first and last pose together, inspect changes in shape, and choose which pictures to keep active.
