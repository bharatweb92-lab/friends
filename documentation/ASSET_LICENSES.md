# Asset & License Documentation

## Summary

**All code, art, audio and data in Chain Brothers 3D are original**, created
for this project, or generated procedurally at runtime. **No third-party,
paid, or proprietary assets** (models, textures, audio, fonts, levels,
branding) are included or depended upon. No assets are downloaded at runtime.

## Engine

- **Godot Engine 4.3** — MIT License.
  The game is built with Godot. Godot's license (MIT) permits use, modification
  and commercial distribution. The engine itself is not vendored into this
  repository; you provide it via the Godot editor/runtime templates (see
  BUILD.md).

## Code

- All GDScript files (`scripts/`, `scenes/`) are original, written for this
  project. No copying of any other project's source code.

## 3D art

- All 3D geometry is **procedurally generated** at runtime from primitive meshes
  (Box, Cone, Cylinder) and simple materials. No imported 3D models, no
  high-poly assets, no texture maps.
- Characters are original low-poly humanoids built from primitives with
  original proportions and procedural animation.
- Environments are original compositions of primitive platforms and
  decorations per world theme.

## Audio

- All sound effects are **synthesized at runtime** via `AudioSynthPlayer`
  (oscillators + envelopes) — no audio sample files.
- Per-world ambient drones and background pads are likewise procedural.
- No third-party audio, no royalty-free sample libraries.

## Fonts & icons

- The UI uses Godot's built-in default font (no bundled font files).
- The app icon (`assets/icons/icon.svg`) is an original SVG drawing.

## Data

- `resources/character_data/characters.json` — original character definitions.
- `resources/game_settings/defaults.json` — original configuration defaults.
- Level data is generated in code (`LevelManager`); no imported level assets.

## No attribution required

Because no third-party assets are used, **no third-party attribution** is
required. The only external component is the Godot Engine (MIT), which does not
require attribution but is appreciated.

## Redistribution

The source project and built APK may be freely distributed. Provide the Godot
MIT license text alongside any binary distribution if required by your
platform's terms.
