#!/usr/bin/env bash
# Write Godot editor settings pointing at the Android SDK and JDK.
#
# Godot 4.3's Android export reads these paths STRICTLY from editor settings
# (no env-var fallback) and fails with "Android SDK path must be configured"
# / "A valid Java SDK path is required" if they are missing:
#   export/android/android_sdk_path -> $ANDROID_SDK_ROOT
#   export/android/java_sdk_path    -> $JAVA_HOME
#
# The editor settings file for Godot 4.3 is editor_settings-4.3.tres in the
# config dir (~/.config/godot on Linux). It is a standard .tres resource where
# each setting is a property line under [resource].
set -euo pipefail

mkdir -p "$HOME/.config/godot"

SDK_PATH="${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}"
JAVA_PATH="${JAVA_HOME:-}"

if [ -z "$SDK_PATH" ] || [ -z "$JAVA_PATH" ]; then
    echo "::error::ANDROID_SDK_ROOT or JAVA_HOME is not set (SDK_PATH='${SDK_PATH}', JAVA_PATH='${JAVA_PATH}')" >&2
    exit 1
fi

cat > "$HOME/.config/godot/editor_settings-4.3.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path="${SDK_PATH}"
export/android/java_sdk_path="${JAVA_PATH}"
EOF

echo "Wrote Godot editor settings:"
cat "$HOME/.config/godot/editor_settings-4.3.tres"
