# Build Instructions — Android APK

This document describes how to compile Chain Brothers 3D into an installable
Android APK. The project targets **Godot 4.3** and the **GL Compatibility**
renderer.

## Prerequisites

| Tool | Minimum version | Notes |
|------|-----------------|-------|
| Godot | 4.3 stable | Editor (to export) or the runtime templates |
| Android SDK | platform-tools + build-tools 34.0.0 | Set `ANDROID_HOME` / SDK path in Godot |
| Android NDK | **23.2.8568313** (exact version Godot 4.3 requires) | Installed with the SDK; Godot looks for it at `$ANDROID_SDK_ROOT/ndk/23.2.8568313` |
| Java | JDK 17 | Required by the Android build tools |
| Keystore | any | Debug keystore is auto-generated for debug builds |

## Build on GitHub (recommended)

The development sandbox cannot run Godot or the Android toolchain, so the
easiest way to produce the APK is **GitHub Actions**. The workflow
`.github/workflows/build-android.yml` provisions JDK 17, the Android SDK
(NDK `23.2.8568313`, build-tools `34.0.0`, platform 34), downloads the Godot
4.3 Linux editor and Android export templates, configures Godot's editor
settings, imports the project, and exports a signed **debug** APK.

**Trigger it:**

1. Push this branch (the workflow also runs on pushes to `main` / `arena/*`).
2. Or run it manually: **Actions → "Build Android APK" → Run workflow**.

When the job finishes, download the **`chain_brothers_3d-debug.apk`** artifact
from the run's **Artifacts** section. This APK is installable on any
ARMv7/ARM64 device running Android 7.0+. It is a debug build (auto-signed with
Godot's debug keystore); for a release build, see the manual steps below.

## One-command build (local machine)

If your machine has Godot 4.3, a JDK, and the Android SDK, build the APK with:

```
./build_apk.sh            # release APK -> builds/chain_brothers_3d.apk
./build_apk.sh --debug    # debug APK
```

The script verifies the toolchain, runs a real headless project import, runs a
real Godot Android export, and checks the resulting APK. Set `GODOT=/path/to/godot`
and `ANDROID_HOME=/path/to/sdk` if they are not on the default search path.

> **Note on the development sandbox:** this project was developed in an
> environment **without** Godot, a JDK, or the Android SDK, and with network
> access restricted to `github.com`, `codeload.github.com`, `npmjs.org` and
> `pypi.org`. The Android SDK/build-tools/NDK are served from `dl.google.com`
> and the Godot engine binary from GitHub release assets — both unreachable
> there — so **the APK could not be compiled in that sandbox**. The script and
> steps below are the reproducible path to produce it on a properly equipped
> machine.

## Manual steps

1. **Open the project.** Launch Godot 4.3 and import
   `project.godot` from the project root. The editor will run an initial import
   (this creates `.godot/` import cache). No internet is required for import —
   all assets are local.

2. **Install Android export templates.** In the editor, go to
   **Manage → Export Templates → Install** and install the Android templates
   matching your Godot 4.3 build.

3. **Set the Android SDK path.** In **Project → Project Settings → Android**,
   set the path to your Android SDK (the directory containing `platforms/`,
   `build-tools/`, `ndk/`). Ensure `adb` is on the path.

4. **Review the export preset.** The bundled preset is in
   `export_presets.cfg` (preset name `Android`). It enables:
   - Architectures: `armeabi-v7a` (ARMv7) and `arm64-v8a` (ARM64).
   - `min_sdk = 24` (Android 7.0), `target_sdk = 34`.
   - Required permissions: `INTERNET` (required by Godot networking even for
     LAN), `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`,
     `CHANGE_WIFI_MULTICAST_STATE`, `CHANGE_WIFI_STATE`, `ACCESS_FINE_LOCATION`.
   - Landscape orientation (set via `display/window/handheld/orientation=4`,
     i.e. `SCREEN_SENSOR_LANDSCAPE` in `project.godot`).
   - ETC2/ASTC texture compression enabled
     (`rendering/textures/vram_compression/import_etc2_astc=true`) — required
     for Godot 4.3's headless Android export to succeed.

5. **Configure signing.** For a debug build, use the auto-generated debug
   keystore. For a release build, supply a release keystore + key alias.

6. **Export.** Go to **Project → Export → Export Android Project**, select the
   `Android` preset, choose your keystore, set the export path
   (`builds/chain_brothers_3d.apk`), and click **Export**.

7. **Install.** Copy the APK to both phones and install:
   ```
   adb install -r builds/chain_brothers_3d.apk
   ```
   Install the **same APK** on both devices so version compatibility checks pass.

## Split architectures (optional)

To reduce per-device APK size, you can export per-ABI (`armeabi-v7a` and
`arm64-v8a`) and install the matching one per device. The default preset builds
both into one APK, which is simplest for two-device testing.

## Verifying the build

After install, launch the app. You should see the splash → main menu. The
diagnostics overlay can be toggled (see ARCHITECTURE.md) to confirm FPS, memory
and draw calls on real hardware.

## Troubleshooting

- **"No Android SDK found"** — set the SDK path in Project Settings → Android.
- **Templates missing** — install the Android export templates matching the
  exact Godot 4.3 version.
- **APK install fails on older devices** — ensure `min_sdk_version` is 24 and
  the device is ARMv7/ARM64.
- **Networking fails on hotspot** — confirm both phones are on the same hotspot
  network; use manual IP join if broadcast discovery is blocked (see
  HOTSPOT_GUIDE.md).
