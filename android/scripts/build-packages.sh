#!/bin/bash
# Builds every shared package's Android part through the umbrella package in ../SharedPackages.
# Usage: android/scripts/build-packages.sh [architecture…]   aarch64 (default), armv7, x86_64
set -euo pipefail
source "$(dirname "$0")/env.sh"

archs=()
for arch in "${@:-aarch64}"; do archs+=(--arch "$arch"); done

skip android build --plain "${archs[@]}" --package-path "$ANDROID_DIR/SharedPackages"
