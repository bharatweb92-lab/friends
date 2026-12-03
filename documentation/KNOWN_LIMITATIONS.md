# Known Limitations & Honest Scope Notes

This document is an honest account of the current state of the project and the
limits of what could be verified in the development environment.

## Environment constraints

- The project was developed in a sandbox **without Godot, the Android SDK, Java
  or physical devices**. Consequently:
  - The **APK was not compiled** in this environment. Build it on a machine with
    the Godot 4.3 + Android toolchain (see BUILD.md).
  - **No on-device runtime testing** (FPS, memory, multiplayer over a real
    hotspot, touch behavior on real screens) was performed here. All runtime
    scenarios in TEST_RESULTS.md require two physical phones.
  - On-device performance numbers in PERFORMANCE_REPORT.md are **design
    targets**, not measured results.

## Static validation performed

- All GDScript parsed cleanly with `gdtoolkit` (`gdparse`) — 0 syntax errors.
- A custom linter verified indentation, delimiter balance, string termination,
  unique `class_name` and resource-path integrity — 0 issues.
- These catch syntax/structure errors, not runtime logic or visual correctness.

## Design-level simplifications (intentional)

- **Chain physics** use a single authoritative distance constraint rather than
  per-link rope simulation. This is a deliberate choice for stability and
  multiplayer sync on low-end hardware, as specified. Levels are designed around
  these simplified mechanics rather than expensive rope collision.
- **Character animation** is procedural (limb rotation) rather than skeletal
  animation clips. It covers all required states but is intentionally lightweight.
- **Audio** is procedurally synthesized (no sample files). It is fully offline
  and asset-free; the sound design is functional rather than sampled.
- **Endless Challenge** generates sequences from the same validated module
  generator as the campaign; it is solvable by design but not hand-tuned per
  run.
- **Level layouts** are deterministically generated from validated modules with
  per-world obstacle vocabulary, ensuring distinctness and solvability. They are
  not hand-sculpted unique maps; the obstacle arrangements and world themes
  differ meaningfully across all 45 levels.
- **Host migration** is intentionally **not** implemented; the design specifies
  not to promise it unless fully tested. If the host leaves, the session ends
  and the last checkpoint is preserved for a fresh start.

## Things to verify on hardware (priority)

1. Build and install the APK; confirm the main menu loads.
2. Two-device host/join over a hotspot with mobile data off.
3. Core loop: movement, jump, chain tension, one cooperative obstacle, a
   checkpoint, and finishing a level together.
4. Disconnect/reconnect behavior.
5. 30-minute stability + FPS/memory on a 2 GB device.

## Configuration knobs

Tunables (chain length, gravity, speeds, ports, resolution, presets) live in
`SettingsManager` and `resources/game_settings/defaults.json`. Network ports are
in `project.godot` under `[multiplayer]`. Adjust on real hardware after
profiling.
