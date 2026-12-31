#!/bin/bash
# Installs what GitHub's xcode-27 runner lacks to build the APK: swiftly, the Skip CLI, the host Swift toolchain and the
# Swift Android SDK with its NDK. The runner has Xcode, Gradle, Java, rustup and the Android SDK. Downloads are pinned by
# version and SHA-256, as in ci-setup.sh (Linux). Only for CI: a Mac is set up by hand (../README.md).
set -euo pipefail

SWIFT_VERSION="6.4.2"
XCODE="/Applications/Xcode_27.2.app"   # the Xcode with that Swift version
SWIFTLY_VERSION="1.2.0"
SWIFTLY_SHA256="a1b48692b00ea6902957423473c87bee7c7f3e18c015a4a09317102f6820b987"
SKIP_VERSION="1.9.27"
SKIP_SHA256="5ac3bba69216c54aa60838ea61d5797acb75688481cade1653aefadc202664f6"

: "${GITHUB_PATH:?run this in a GitHub workflow}" "${GITHUB_ENV:?}" "${RUNNER_TEMP:?}"

fetch() { # url sha256 file
    curl --fail --silent --show-error --location --retry 3 --output "$3" "$1"
    echo "$2  $3" | shasum -a 256 --check --quiet
}

sudo xcode-select --switch "$XCODE"

downloads="$(mktemp -d "$RUNNER_TEMP/downloads.XXXXXX")"

fetch "https://download.swift.org/swiftly/darwin/swiftly-$SWIFTLY_VERSION.pkg" "$SWIFTLY_SHA256" \
    "$downloads/swiftly.pkg"
installer -pkg "$downloads/swiftly.pkg" -target CurrentUserHomeDirectory
"$HOME/.swiftly/bin/swiftly" init --assume-yes --skip-install --quiet-shell-followup
source "$HOME/.swiftly/env.sh"

fetch "https://github.com/skiptools/skip/releases/download/$SKIP_VERSION/skip-macos.zip" "$SKIP_SHA256" \
    "$downloads/skip.zip"
unzip -q "$downloads/skip.zip" -d "$HOME/skip-cli"
skip_bin="$(dirname "$(find "$HOME/skip-cli" -type f -name skip -perm -u+x | head -1)")"
export PATH="$skip_bin:$PATH"

# Installs the toolchain with swiftly, the SDK with `swift sdk install` and its checksum, and the NDK the SDK needs.
skip android sdk install --plain --version "$SWIFT_VERSION"

{
    echo "$skip_bin"
    echo "$SWIFTLY_BIN_DIR"
} >> "$GITHUB_PATH"
{
    echo "SWIFTLY_HOME_DIR=$SWIFTLY_HOME_DIR"
    echo "SWIFTLY_BIN_DIR=$SWIFTLY_BIN_DIR"
} >> "$GITHUB_ENV"
