#!/bin/bash
# Builds the debug APK. Usage: android/scripts/build.sh [gradle task, default assembleDebug]
set -euo pipefail
source "$(dirname "$0")/env.sh"

gradle -p "$ANDROID_DIR/Android" "${1:-assembleDebug}" --console=plain
