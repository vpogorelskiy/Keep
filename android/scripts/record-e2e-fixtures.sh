#!/bin/bash
# Records the space files the end-to-end tests start from (android/e2e/fixtures/) on the running emulator or device.
# Run it after changing Tests/AndroidTests/EndToEndFixtures. Usage: android/scripts/record-e2e-fixtures.sh
set -euo pipefail
source "$(dirname "$0")/env.sh"

DEVICE_DIR="/data/local/tmp/keep-e2e"
FIXTURES="$ANDROID_DIR/e2e/fixtures"

adb shell rm -rf "$DEVICE_DIR"
skip android test --plain --package-path "$ANDROID_DIR" --env RECORD_E2E_FIXTURES=1
mkdir -p "$FIXTURES"
for name in space shared; do
    adb pull "$DEVICE_DIR/$name/keep.keep" "$FIXTURES/$name.keep"
done
adb shell rm -rf "$DEVICE_DIR"
