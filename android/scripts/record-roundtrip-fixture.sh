#!/bin/bash
# Records edited-on-android.keep, the Android half of AutomergeStore's CrossPlatformRoundTripTests (ADR 0077):
# on the running emulator or device, opens the iOS-written fixture, edits it and pulls the result into the test
# fixtures. Usage: android/scripts/record-roundtrip-fixture.sh
set -euo pipefail
source "$(dirname "$0")/env.sh"

DEVICE_FILE="/data/local/tmp/keep-roundtrip/edited-on-android.keep"
FIXTURE="$REPO_DIR/shared/Packages/Services/AutomergeStore/Tests/AutomergeStoreTests/Fixtures/RoundTrip/edited-on-android.keep"

adb shell rm -f "$DEVICE_FILE"
# The other round-trip tests fail until both fixtures exist; the recording is checked by the pull below.
skip android test --plain --package-path "$REPO_DIR/shared/Packages/Services/AutomergeStore" \
    --env RECORD_ROUNDTRIP_FIXTURES=1 || true
adb pull "$DEVICE_FILE" "$FIXTURE"
echo "Recorded $FIXTURE"
