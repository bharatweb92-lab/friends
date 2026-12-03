# CHAIN BROTHERS 3D

A cooperative 3D platforming adventure for **two Android smartphones**, built with
**Godot 4.3** (GDScript, GL Compatibility renderer). Two cartoon brothers are
permanently linked by a chain; they must work together across **45 levels** in
**five distinct worlds** to reach the finish. The game runs **fully offline**
over a local hotspot or shared Wi-Fi — no internet, no accounts, no cloud, no
ads, no in-app purchases.

> This is a complete, installable Godot source project. It is **original**: no
> proprietary assets, maps, characters, branding, music or code from any other
> game are included. All art, audio and code are original or generated.

---

## 1. Core features

- **Offline two-device multiplayer** — one phone hosts (authoritative server +
  Player 1), the second joins as Player 2 over a mobile hotspot or shared Wi-Fi.
- **Lightweight authoritative chain physics** — a single distance constraint
  solved with a bounded number of iterations (no dozens of rigid-body links).
  Slack/tension, balanced pulling, cooperative recovery, anti-oscillation and
  anti-tunneling safeguards. Chain tension indicator (green/yellow/red) +
  optional vibration at max stretch.
- **Polished third-person controller** — walk/run/sprint/jump, air movement,
  smooth accel/decel, slope handling, moving-platform riding, jump buffering,
  coyote time, landing/falling detection, checkpoint respawn, cooperative
  pulling/boosting, interaction. All movement constants are configurable.
- **Procedural low-poly characters** with lightweight animations for every
  state (idle, walk, run, jump, fall, land, pull, victory) and 8 unlockable
  character appearances.
- **45-level campaign** across five worlds (Sky Islands, Lava Kingdom, Frozen
  Kingdom, Crazy Factory, Cosmic Kingdom), 9 levels each, generated from
  validated reusable modules so every level is distinct yet solvable.
- **Cooperative obstacle library** — dual pressure plates + gates, cooperative
  boost/jump pads, shared & cooperative moving platforms, elevators, balance
  platforms, vanishing tiles, rotating/orbit platforms, conveyors, gravity
  zones, magnet platforms, synchronized jump pads, shared checkpoints.
- **Five game modes** — Adventure, Time Attack, Hardcore, Endless Challenge,
  Practice.
- **Authoritative host networking** — fixed-rate physics, 18 Hz compact
  snapshots (unreliable/ordered), reliable RPCs for critical events, input
  sequence handling, client prediction + server reconciliation, remote
  interpolation, heartbeats, connection timeout and automatic reconnection.
- **Full touch control layer** — floating joystick, jump/sprint/pull/interact
  buttons, swipe-to-rotate camera with collision avoidance, multitouch,
  left-handed layout, adjustable size/sensitivity/opacity.
- **Premium UI** — splash/main menu, host/join screens, lobby, character
  select, world/level select, HUD, pause, settings, tutorial, level complete,
  reconnecting, credits.
- **Local save system** — versioned, atomic JSON in `user://`; stars, best
  times, coins, unlocks, achievements, settings, last checkpoint.
- **Audio** — fully offline procedural SFX (synthesized, no binary assets) and
  per-world ambient drones, with separate music/SFX/ambient volumes.
- **Graphics presets** — Ultra Low / Low (default for 2 GB) / Medium / High,
  plus adaptive performance mode.
- **Performance budget** — targets 30 FPS on 2 GB devices, low internal
  resolution, shared materials, simplified collision, object pooling, single
  active level loaded at a time.

## 2. Project structure

```
ChainBrothers3D/
  project.godot            Engine config, autoloads, input map, GL Compatibility
  export_presets.cfg       Android export preset (ARM64/ARMv7, permissions)
  scenes/                  Scene entry points (main menu) and reserved dirs
  scripts/
    autoload/              GameManager, SettingsManager, SaveManager, AudioManager,
                           PerformanceManager, NetworkManager, LevelManager,
                           InputManager, UIManager
    networking/            reserved for low-level networking helpers
    player/                PlayerController, CameraRig
    physics/               ChainConstraint (authoritative chain solver)
    gameplay/              LevelBuilder, GameplayController, obstacle modules
    progression/           reserved for progression helpers
    optimization/          reserved for optimization helpers
    menus/                 MainMenu (boot + main scene)
  resources/
    level_data/            (level metadata lives in code; see LevelManager)
    character_data/        characters.json (8 characters)
    game_settings/         defaults.json (all tunables)
  assets/                  icons, placeholder asset dirs
  tests/                   validate_gd.py (GDScript linter), gdtoolkit checks
  documentation/           Build, hotspot, performance, test & license docs
  builds/                  APK output directory (git-ignored)
```

Autoload managers separate concerns: `GameManager` (state machine),
`NetworkManager` (host/join/discovery/packets), `LevelManager` (level data +
progression), `SaveManager` (persistence), `AudioManager`, `SettingsManager`,
`PerformanceManager`, `InputManager` (touch layer), `UIManager` (screens).

## 3. Requirements

- **Godot 4.3** stable (Editor or runtime templates).
- **Android SDK** with platform tools for APK export.
- Two **Android 7.0+** devices (one with ~2 GB RAM recommended for the target
  experience). ARM64 and ARMv7 are both configured.

## 4. Build the APK

See **[documentation/BUILD.md](documentation/BUILD.md)** for the full procedure.

**Easiest path — build on GitHub.** The workflow
`.github/workflows/build-android.yml` provisions the full Godot 4.3 + Android
toolchain on a GitHub runner and exports a signed debug APK. Push this branch,
or run **Actions → "Build Android APK" → Run workflow**, then download the
**`chain_brothers_3d-debug.apk`** artifact from the run's **Artifacts** section.

**Local build** on a machine with Godot 4.3 + JDK + Android SDK, the fastest
path is one command:

```
./build_apk.sh            # release APK -> builds/chain_brothers_3d.apk
./build_apk.sh --debug    # debug APK
```

Manual quick start:

1. Install Godot 4.3 and the Android SDK/build-tools.
2. Open the project in Godot 4.3 (it will import on first open).
3. Install the Android export templates inside Godot (Editor → Management →
   Export Templates).
4. Configure the Android SDK path in Godot's export settings.
5. Export with the bundled preset: **Project → Export → Export Android Project**,
   choose the `Android` preset, pick a keystore (or use the debug keystore),
   and export. The APK is written to `builds/chain_brothers_3d.apk`.
6. Install the same APK on both phones.

> **Environment note:** this repository was developed in a sandbox **without**
> Godot, the Android SDK, Java or physical devices, so the APK could not be
> compiled locally there. All GDScript has been statically validated with
> `gdtoolkit` (`gdparse`, the Godot-4 GDScript parser) — see
> **[documentation/TEST_RESULTS.md](documentation/TEST_RESULTS.md)**. Use the
> GitHub Actions workflow above (or the local steps) to produce the APK.

## 5. Play offline (hotspot guide)

See **[documentation/HOTSPOT_GUIDE.md](documentation/HOTSPOT_GUIDE.md)**.

1. Player 1 enables **mobile hotspot** (or both join a shared Wi-Fi router —
   internet is **not** required).
2. Player 2 connects to that hotspot/Wi-Fi.
3. Both open the game. Player 1 → **Play Offline Multiplayer → Host Game →
   Create Room**.
4. Player 2 → **Play Offline Multiplayer → Join Game**, picks the discovered
   room (or enters the host's local IP manually as a fallback).
5. Both enter the lobby, confirm ready, and the host starts the level.

Default ports: game `7777` (UDP), discovery `7778` (UDP). Both are configurable
in `project.godot`.

## 6. Testing & quality

- GDScript static validation: `python3 tests/validate_gd.py` and
  `gdparse`/`gdlint` from `gdtoolkit` across every script.
- See **[documentation/TEST_RESULTS.md](documentation/TEST_RESULTS.md)** for the
  scenario matrix and what could/could not be executed in this environment.
- See **[documentation/PERFORMANCE_REPORT.md](documentation/PERFORMANCE_REPORT.md)**
  for the engineering budgets and optimization strategy.

## 7. Documentation index

- [BUILD.md](documentation/BUILD.md) — full Android build instructions.
- [HOTSPOT_GUIDE.md](documentation/HOTSPOT_GUIDE.md) — offline connection guide.
- [ARCHITECTURE.md](documentation/ARCHITECTURE.md) — systems & networking design.
- [PERFORMANCE_REPORT.md](documentation/PERFORMANCE_REPORT.md) — optimization budgets.
- [TEST_RESULTS.md](documentation/TEST_RESULTS.md) — QA scenarios & results.
- [KNOWN_LIMITATIONS.md](documentation/KNOWN_LIMITATIONS.md) — honest scope notes.
- [ASSET_LICENSES.md](documentation/ASSET_LICENSES.md) — asset licensing.

## 8. License

All original code and assets in this project. See
[documentation/ASSET_LICENSES.md](documentation/ASSET_LICENSES.md).
