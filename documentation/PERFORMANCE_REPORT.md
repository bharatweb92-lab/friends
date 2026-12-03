# Performance Optimization Report

## Target hardware

- 2 GB system RAM, entry-level/older mobile SoC, OpenGL ES 3.0+ GPU,
  Android 7.0+. Goal: **stable 30 FPS** with minimal spikes, no overheating,
  no leaks, no stutter in multiplayer.

## Engineering budgets

These are the design targets applied to every system; they are adjusted during
on-device profiling.

| Metric | Target |
|--------|--------|
| Internal resolution (Low, default) | ~540p |
| Ultra-low resolution | ~360–480p |
| Frame limit | 30 FPS (Ultra/Low), optional 60 (Medium/High) |
| Process memory (PSS) | < 350 MB |
| APK size | < 100 MB |
| Character model | ~1,000–3,000 triangles |
| Visible scene geometry | < 50,000 triangles |
| Textures | 128×128 to 512×512 |
| Draw calls (typical low-quality scene) | < 80 |
| Network snapshots | ~18 Hz |

## Techniques applied

- **GL Compatibility** renderer (set in `project.godot`).
- **Shared materials** and `mesh_override` reuse; unshaded materials where
  appropriate to cut GPU cost.
- **Procedural geometry** (Box/Cone/Cylinder meshes) — no high-poly models or
  large textures, so no texture atlasing/compression overhead is required.
- **Primitive collision shapes** (Box/Capsule/Sphere) — cheap broadphase and
  no complex mesh colliders.
- **Authoritative single-constraint chain** — no per-link rigid bodies, keeping
  CPU and sync cost minimal.
- **Object pooling** for SFX players and reusable obstacle modules.
- **Single active level** — only the current level is instantiated; exiting a
  level frees it. No all-45-loaded-at-once behavior.
- **Reusable obstacle modules** shared across worlds.
- **Compact network packets** (binary `PackedByteArray` snapshots) at a fixed
  18 Hz; reliable RPCs only for critical events.
- **Adaptive performance** — drops the graphics preset on sustained frame drops
  (visual-only; never alters physics or sync).
- **No per-frame allocations** in hot paths (snapshot packing uses fixed
  structures; obstacle logic avoids allocating in `_physics_process`).
- **Audio** is procedurally synthesized (no sample decoding) with pooled,
  limited concurrent playback.

## Graphics presets

- **Ultra Low** — ~360p, 30 FPS, no shadows, minimal particles/effects.
- **Low (default for 2 GB)** — ~540p, 30 FPS, simplified shadows, reduced decor.
- **Medium** — ~720p, improved decor, limited shadows, optional 60 FPS.
- **High** — higher resolution, improved textures, enhanced shadows, optional
  60 FPS. **Never auto-selected on first launch**; Low is suggested for
  ≤ 2 GB devices.

## Profiling status (honest)

The development sandbox used to build this project **lacked Godot, the Android
SDK and physical devices**, so on-device FPS, memory and draw-call measurements
were **not** captured here. The budgets above are the design targets encoded in
the code (resolution scaling, preset selection, geometry/material strategy,
network rate). To obtain real measurements:

1. Build the APK (see BUILD.md) and run on a 2 GB reference device.
2. Enable the diagnostics overlay in `PerformanceManager`.
3. Record FPS, frame time, PSS memory and draw calls over a 30-minute session
   on both host and client (the host does extra simulation + networking).
4. Tune `SettingsManager` defaults and the per-preset render scales against the
   measured numbers.

The overlay exposes: FPS, frame time, process memory, draw calls, physics
processing time, network latency and packet counts.
