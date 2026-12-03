# Build Instructions — Android APK

This document describes how to compile Chain Brothers 3D into an installable
Android APK. The project targets **Godot 4.3** and the **GL Compatibility**
renderer.

## Prerequisites

| Tool | Minimum version | Notes |
|------|-----------------|-------|
| Godot | 4.3 stable | Editor (to export) or the runtime templates |
| Android SDK | platform-tools + build-tools | Set `ANDROID_HOME` / SDK path in Godot |
| Android NDK | r25+ (as required by Godot 4.3) | Provided via Godot's export; installed with the SDK |
| Java | JDK 17 | Required by the Android build tools |
| Keystore | any | Debug keystore is fine for testing |

## One-command build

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
   - `min_sdk_version = 24` (Android 7.0), `target_sdk_version = 34`.
   - Required permissions: `INTERNET` (required by Godot networking even for
     LAN), `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`,
     `CHANGE_WIFI_MULTICAST_STATE`, `CHANGE_WIFI_STATE`, `ACCESS_FINE_LOCATION`.
   - Large heap enabled for 2 GB devices.
   - Landscape orientation.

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
