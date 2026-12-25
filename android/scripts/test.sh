#!/bin/bash
# Runs shared packages' unit tests on the running emulator or device. Every package runs even when one before it fails,
# and a package whose run reports no executed test fails too.
# Usage: android/scripts/test.sh [package folder under ios/Packages…]   default Core/CoreDomain
set -euo pipefail
source "$(dirname "$0")/env.sh"

log="$(mktemp)"
failed=()
for package in "${@:-Core/CoreDomain}"; do
    echo "▸ tests of $package"
    if ! skip android test --plain --package-path "$REPO_DIR/ios/Packages/$package" 2>&1 | tee "$log"; then
        failed+=("$package: failed")
    elif ! grep -qE 'Executed [1-9][0-9]* tests?|Test run with [1-9][0-9]* tests?' "$log"; then
        failed+=("$package: no test ran")
    fi
done
rm -f "$log"

if (( ${#failed[@]} )); then
    printf 'error: %s\n' "${failed[@]}" >&2
    exit 1
fi
