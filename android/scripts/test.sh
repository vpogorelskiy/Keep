#!/bin/bash
# Runs a shared package's unit tests on the running emulator or device.
# Usage: android/scripts/test.sh [package folder under ios/Packages, default Core/CoreDomain]
set -euo pipefail
source "$(dirname "$0")/env.sh"

skip android test --plain --package-path "$REPO_DIR/ios/Packages/${1:-Core/CoreDomain}"
