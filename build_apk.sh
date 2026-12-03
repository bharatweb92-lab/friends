#!/usr/bin/env bash
#
# build_apk.sh — build Chain Brothers 3D into an installable Android APK.
#
# This script automates the full Godot 4.3 -> Android APK pipeline on a machine
# that has the required toolchain. It performs real checks, runs a real Godot
# import, and runs a real Godot Android export. It does NOT fake anything.
#
# Required on the host machine:
#   1. Godot 4.3 stable (editor or runtime) with Android export templates
#      installed (Editor -> Management -> Export Templates -> Install).
#   2. A JDK (17 recommended) on PATH.
#   3. Android SDK with build-tools + platform + NDK, and ANDROID_HOME/
#      ANDROID_SDK_ROOT pointing at it.
#
# Usage:
#   ./build_apk.sh            # release build -> builds/chain_brothers_3d.apk
#   ./build_apk.sh --debug    # debug build
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

APK_DIR="builds"
APK_NAME="chain_brothers_3d.apk"
APK_PATH="$APK_DIR/$APK_NAME"
MODE="release"
if [[ "${1:-}" == "--debug" ]]; then
    MODE="debug"
fi

log()  { printf '\033[1;34m[build]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ ok ]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[fail]\033[0m %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }

# ---- 1. Locate Godot 4.3 ----------------------------------------------------
GODOT_BIN="${GODOT:-}"
if [[ -z "$GODOT_BIN" ]]; then
    for cand in godot4 godot; do
        if command -v "$cand" >/dev/null 2>&1; then GODOT_BIN="$cand"; break; fi
    done
fi
[[ -n "$GODOT_BIN" ]] || die "Godot not found. Install Godot 4.3 or set GODOT=/path/to/godot"

log "Using Godot: $GODOT_BIN"
# Verify the engine is a Godot 4 build (>= 4.3).
GODOT_VER="$("$GODOT_BIN" --version 2>/dev/null || true)"
log "Godot version: ${GODOT_VER:-unknown}"
case "$GODOT_VER" in
    4.3*|4.4*|4.5*) ok "Godot version compatible (${GODOT_VER})" ;;
    *) die "Expected Godot 4.3+; detected '${GODOT_VER:-unknown}'. Adjust to the project's engine version." ;;
esac

# ---- 2. Verify JDK ---------------------------------------------------------
if ! command -v java >/dev/null 2>&1; then
    die "Java (JDK) not found on PATH. Install JDK 17+ for the Android build tools."
fi
ok "Java: $(java -version 2>&1 | head -1)"

# ---- 3. Locate Android SDK -------------------------------------------------
SDK_ROOT="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z "$SDK_ROOT" ]]; then
    for cand in "$HOME/Android/Sdk" "$HOME/android-sdk" /opt/android-sdk /usr/lib/android-sdk; do
        if [[ -d "$cand" ]]; then SDK_ROOT="$cand"; break; fi
    done
fi
[[ -n "$SDK_ROOT" && -d "$SDK_ROOT" ]] \
    || die "Android SDK not found. Set ANDROID_HOME (or ANDROID_SDK_ROOT) to your SDK root."

export ANDROID_HOME="$SDK_ROOT"
export ANDROID_SDK_ROOT="$SDK_ROOT"
log "Android SDK: $SDK_ROOT"

# Sanity-check for the pieces Godot's exporter needs.
[[ -d "$SDK_ROOT/platforms" ]]    || die "SDK missing 'platforms/' — run sdkmanager to install a platform."
[[ -d "$SDK_ROOT/build-tools" ]]  || die "SDK missing 'build-tools/' — run sdkmanager to install build-tools."
[[ -d "$SDK_ROOT/ndk" ]]          || log "WARNING: no NDK found under SDK; Godot may need it for native builds."

# ---- 4. Import the project (generates .godot import cache) ----------------
log "Importing project (headless)..."
"$GODOT_BIN" --headless --import || die "Project import failed. Fix any import/parse errors and retry."
ok "Project imported."

# ---- 5. Export the APK -----------------------------------------------------
mkdir -p "$APK_DIR"
if [[ "$MODE" == "debug" ]]; then
    log "Exporting DEBUG APK..."
    "$GODOT_BIN" --headless --export "Android" "$APK_PATH" \
        || die "Debug export failed. If the SDK path is unknown to Godot, open the project in the editor once and set it under Project -> Project Settings -> Android."
else
    log "Exporting RELEASE APK..."
    "$GODOT_BIN" --headless --export-release "Android" "$APK_PATH" \
        || die "Release export failed. If the SDK path is unknown to Godot, open the project in the editor once and set it under Project -> Project Settings -> Android, and configure a release keystore in the export preset."
fi

# ---- 6. Verify ------------------------------------------------------------
if [[ -f "$APK_PATH" ]]; then
    SIZE="$(du -h "$APK_PATH" | cut -f1)"
    ok "APK built: $APK_PATH ($SIZE)"
    log "Install on both phones:  adb install -r $APK_PATH"
    exit 0
else
    die "Export finished but no APK was produced at $APK_PATH."
fi
