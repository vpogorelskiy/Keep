#!/bin/bash
# Runs the end-to-end tests (android/e2e/flows) with Maestro on a running emulator. Every flow starts from a fresh
# app with known data, and every failure is reported: nothing is retried. Writing flows: android/e2e/README.md.
#
# Usage: android/scripts/e2e.sh [--apk <path>] [--repeat <n>] [flow…]
#   --apk     installs this debug APK instead of building one (CI builds it on another machine)
#   --repeat  runs the whole set n times in a row
#   flow      file names in e2e/flows without .yaml; all of them by default
# The emulator: the one in ANDROID_SERIAL, or the only one running.
set -euo pipefail

ANDROID_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
E2E_DIR="$ANDROID_DIR/e2e"
ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
export MAESTRO_CLI_NO_ANALYTICS=1 MAESTRO_DISABLE_UPDATE_CHECK=true MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED=true

# The debug app; the release app next to it is left alone.
APP_ID="com.vpogorelskiy.keep.dev"
# The screen lock the App lock flow unlocks with. It is set for that flow only.
PIN="1234"
DOWNLOADED_FIXTURE="/sdcard/Download/keep-e2e-shared.keep"
CREATED_SPACE="keep-e2e-created"

apk=""
repeat=1
flows=()
while (( $# )); do
    case "$1" in
        --apk) apk="$2"; shift 2 ;;
        --repeat) repeat="$2"; shift 2 ;;
        -*) echo "error: unknown option $1" >&2; exit 2 ;;
        *) flows+=("$1"); shift ;;
    esac
done
if (( ! ${#flows[@]} )); then
    for file in "$E2E_DIR"/flows/*.yaml; do
        flows+=("$(basename "$file" .yaml)")
    done
fi
for flow in "${flows[@]}"; do
    [[ -f "$E2E_DIR/flows/$flow.yaml" ]] || { echo "error: no flow e2e/flows/$flow.yaml" >&2; exit 2; }
done

if [[ -z "${ANDROID_SERIAL:-}" ]]; then
    devices=()
    while read -r serial state; do
        [[ "$state" == device ]] && devices+=("$serial")
    done < <(adb devices | tail -n +2)
    if (( ${#devices[@]} != 1 )); then
        echo "error: ${#devices[@]} devices are connected: set ANDROID_SERIAL to the emulator to test on" >&2
        exit 1
    fi
    ANDROID_SERIAL="${devices[0]}"
fi
export ANDROID_SERIAL

# The tests erase Keep's data and set a screen lock: never on a phone someone uses.
if [[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" != 1 ]]; then
    echo "error: $ANDROID_SERIAL isn't an emulator" >&2
    exit 1
fi
if ! adb shell locksettings verify >/dev/null 2>&1; then
    echo "error: $ANDROID_SERIAL has a screen lock; remove it: adb shell locksettings clear --old <pin>" >&2
    exit 1
fi

maestro="$("$ANDROID_DIR/scripts/maestro.sh")"

if [[ -z "$apk" ]]; then
    "$ANDROID_DIR/scripts/build.sh"
    apk="$ANDROID_DIR/.build/Android/app/outputs/apk/debug/app-debug.apk"
fi

has_pin=0
remove_pin() {
    (( has_pin )) || return 0
    # `verify` without a credential succeeds only when there is no lock: an interrupted run may not have set it yet.
    if adb shell locksettings clear --old "$PIN" >/dev/null || adb shell locksettings verify >/dev/null 2>&1; then
        has_pin=0
    else
        echo "error: couldn't remove the PIN: adb shell locksettings clear --old $PIN" >&2
        return 1
    fi
}
cleanup() {
    local status=$?
    remove_pin || status=1
    adb shell rm -f "$DOWNLOADED_FIXTURE" "/sdcard/Download/$CREATED_SPACE*" || true
    for scale in "${scales[@]}"; do
        adb shell settings put global "$scale" 1 || true
    done
    adb shell settings put system screen_off_timeout "$screen_off_timeout" || true
    exit "$status"
}
scales=(window_animation_scale transition_animation_scale animator_duration_scale)
screen_off_timeout="$(adb shell settings get system screen_off_timeout | tr -d '\r')"
[[ "$screen_off_timeout" =~ ^[0-9]+$ ]] || screen_off_timeout=60000
trap cleanup EXIT
trap 'exit 130' INT TERM

# A screen that goes to sleep fails whatever flow comes next.
adb shell settings put system screen_off_timeout 1800000
for scale in "${scales[@]}"; do
    adb shell settings put global "$scale" 0
done
adb install -r "$apk" >/dev/null

# A flow says what it starts from in its first lines: "# fixture: <name>" (e2e/fixtures/<name>.keep as the space;
# none: a new install) and "# needs: screen-lock | shared-file".
header() {
    sed -n "s/^# $2: *//p" "$E2E_DIR/flows/$1.yaml"
}

prepare() {
    local flow="$1" fixture needs
    fixture="$(header "$flow" fixture)"
    needs="$(header "$flow" needs)"
    adb shell input keyevent KEYCODE_WAKEUP
    adb shell wm dismiss-keyguard
    adb shell pm clear "$APP_ID" >/dev/null
    adb shell rm -f "$DOWNLOADED_FIXTURE" "/sdcard/Download/$CREATED_SPACE*"
    if [[ -n "$fixture" ]]; then
        # `run-as` works only for a debuggable app, so nothing can seed a release build (ADR 0092).
        adb shell run-as "$APP_ID" mkdir -p files
        # Not `exec-in`: it can return before the file is written, and it drops the command's exit status.
        adb shell -T "run-as $APP_ID sh -c 'cat > files/keep.keep'" < "$E2E_DIR/fixtures/$fixture.keep"
        local copied
        copied="$(adb shell run-as "$APP_ID" stat -c %s files/keep.keep | tr -d '\r')"
        if [[ "$copied" != "$(wc -c < "$E2E_DIR/fixtures/$fixture.keep" | tr -d ' ')" ]]; then
            echo "error: the fixture $fixture didn't reach the app" >&2
            exit 1
        fi
    fi
    if [[ "$needs" == *shared-file* ]]; then
        adb push "$E2E_DIR/fixtures/shared.keep" "$DOWNLOADED_FIXTURE" >/dev/null
        adb shell content call --uri content://media/ --method scan_volume --arg external_primary >/dev/null
    fi
    if [[ "$needs" == *screen-lock* ]]; then
        # Before the call: if it is interrupted after the device took the PIN, the trap still removes it.
        has_pin=1
        adb shell locksettings set-pin "$PIN" >/dev/null
    fi
}

output="$E2E_DIR/output"
rm -rf "$output"
failures=()
passed=0
for (( round = 1; round <= repeat; round++ )); do
    for flow in "${flows[@]}"; do
        echo "▸ round $round: $flow"
        prepare "$flow"
        if "$maestro" --device "$ANDROID_SERIAL" test -e PIN="$PIN" -e CREATED_SPACE="$CREATED_SPACE" \
            --debug-output "$output/$round/$flow" --flatten-debug-output "$E2E_DIR/flows/$flow.yaml"; then
            passed=$((passed + 1))
        else
            failures+=("round $round: $flow")
            mkdir -p "$output/$round/$flow"
            adb logcat -d -t 2000 > "$output/$round/$flow/logcat.txt" 2>/dev/null || true
        fi
        remove_pin
    done
done

echo
echo "End-to-end: $passed passed, ${#failures[@]} failed (${#flows[@]} flows, $repeat round(s))"
if (( ${#failures[@]} )); then
    printf 'failed: %s\n' "${failures[@]}"
    echo "Maestro's logs and screenshots: $output"
    exit 1
fi
