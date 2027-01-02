# ELYNDRA — Persistent Project Instructions (MANDATORY)

- **Project root**: `/Users/emerson/development/ELYNDRA`
- **Engine**: Godot 4.8
- **3D authoring**: Blender 5.3.1
- **Target**: Android and iOS
- **Game mode**: Offline single-player

## Rule 1 — Read before writing
- Read the actual target scripts, scenes, resources, and callers before editing.
- Confirm exact method names, signal names, parameter counts, return types, exported properties, node paths, and resource paths.
- Never invent methods such as `.make()` or `.create()` unless they exist in the actual project.
- Trace dependencies before modifying a class used by other scenes.
- If the required source file is missing, stop and report the missing path. Do not fabricate a replacement from partial context.

## Rule 2 — Strict Godot 4.8 GDScript
- Always put `class_name` and `extends` on separate lines.
- Use Godot 4.8 syntax and APIs only.
- Never use `:=` when assigning to an existing property; use `=`. Only use `:=` for new `var` declarations where the right-hand side has a guaranteed non-Variant type.
- Explicitly type ambiguous variables, especially values returned by `instantiate()`, `load()`, arrays, dictionaries, and dynamic node lookups.
- Never use `max()`, `min()`, `clamp()`, or `lerp()` with `:=` (they return `Variant` and fail strict typing). Prefer typed numeric functions: `maxf()`, `minf()`, `clampf()`, `lerpf()`, `maxi()`, and `mini()` and explicit types (`: float`, `: int`, `: bool`, `: String`).
- Do not use Python-style keyword arguments.
- Declare every local variable with `var`; do not leave bare assignments.
- Match actual return types. Do not compare booleans with numbers or treat a boolean result as a damage amount.
- Fix warnings caused by modified code. Do not silence warnings by disabling project-wide checks or broadly suppressing diagnostics.

## Rule 3 — Preserve working systems
- Do not replace entire scripts for a localized bug.
- Make the smallest coherent patch and normally touch only 1–3 files per bounded task.
- Keep `.tscn` files minimal (root node + attached `.gd` script). Do NOT hand-write complex `sub_resource` blocks or fake `uid://` paths. Build child nodes cleanly in `_ready()`.
- Preserve player movement, jump, dodge, animation, combat, camera, interaction, mobile controls, and male/female protagonist selection unless the task specifically requires a change.
- Do not overwrite `project.godot`, existing protagonist assets (`HERO_MALE*`, `HERO_FEMALE*`), or working scenes from earlier phases without a verified reason.
- Do not introduce external asset downloads or plugins.
- Keep the game offline and single-player.
- Use Blender 5.3.1 for any newly authored 3D models, rigs, or animations. Preserve `.blend` source files and the existing GLB import pipeline.

## Rule 4 — Safe implementation
- Back up affected files or use the existing Git workflow before substantial changes.
- Do not create duplicate controllers, state machines, input handlers, signal connections, or timers.
- Keep one authoritative source of truth for each gameplay state.
- Separate action-active state from cooldown/recovery timers.
- Ensure cleanup runs on completion, interruption, scene exit, character swap, and disable.
- Avoid per-frame timer resets and unbounded effect/node creation.
- Never put secrets or API keys in source code, logs, commits, or game builds.

## Rule 5 — Verification is mandatory
Before reporting a task complete:
1. Run the Godot 4.8 project import/check required for the change:
   `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/emerson/development/ELYNDRA --import`
2. Run a direct parse check on modified scripts when supported by the installed Godot version.
3. Run every affected scene headlessly:
   `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/emerson/development/ELYNDRA --quit --scene <affected_scene_path>`
4. Run relevant automated tests and perform a manual in-editor/gameplay check where visual or input behavior is involved.
5. Inspect full stdout and stderr, exit codes, and Godot output.
6. Compare warnings/errors with the pre-change baseline. Do not claim zero warnings if any remain.
7. Fix newly introduced errors and warnings before completion.
8. If validation fails twice with the same blocker, stop retrying blindly and report the exact error and line.
9. Do not claim Android/iOS device validation unless the build was actually run on that device or a clearly identified emulator.
10. Do not commit code unless the project owner explicitly asks. Never use `git commit --no-verify`.

Note on verification scripts & hooks:
- If an existing `scripts/dev/verify_godot.sh` is present, inspect and use it. If absent or empty, create a project-local verification script only if it can be implemented reliably using the installed Godot executable and the project's actual scene paths.
- Do not install or overwrite Git hooks without inspecting existing hooks and explaining the effect.
- A log scanner is not proof that every possible runtime issue is absent.

## Rule 6 — Honest reporting
Every task report must state:
- exact files changed;
- root cause and relevant function/line;
- exact commands and scenes tested;
- actual exit codes and test results;
- warnings/errors remaining;
- what was not tested;
- Git status and whether anything was committed.

Use `COMPLETE`, `PARTIAL`, or `BLOCKED`. Never invent evidence, screenshots, successful builds, or test results. Do not start a later phase automatically.
