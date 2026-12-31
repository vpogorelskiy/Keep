#!/bin/bash
# Builds the debug APK, installs it on the running emulator or device and starts it.
set -euo pipefail
source "$(dirname "$0")/env.sh"

gradle -p "$ANDROID_DIR/Android" installDebug --console=plain
adb shell am start -n com.vpogorelskiy.keep.dev/keep.module.MainActivity
