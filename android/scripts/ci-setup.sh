#!/bin/bash
# Installs what a GitHub ubuntu-24.04 runner lacks for the Android scripts: swiftly, the Skip CLI, the host Swift
# toolchain and the Swift Android SDK with its NDK. Downloads are pinned by version and SHA-256. Only for CI: a Mac is
# set up by hand (../README.md). The versions are the ones listed there and in ci-setup-mac.sh; change all of them together.
set -euo pipefail

SWIFT_VERSION="6.4.2"       # the host toolchain and the Android SDK; Xcode 27.2 has the same
SWIFTLY_VERSION="1.2.0"
SWIFTLY_SHA256="0b26b568811404374c7d7f07276b6aad4145db5d1893a45f307de6a94ca8d9c3"
SKIP_VERSION="1.9.27"       # the plugin's revision in ../Package.resolved
SKIP_SHA256="4b34edb3c7ea0e2d791de524ced29184e0fea9f623ed2ff90a6ca6d1740c9149"

: "${GITHUB_PATH:?run this in a GitHub workflow}" "${RUNNER_TEMP:?}"

fetch() { # url sha256 file
    curl --fail --silent --show-error --location --retry 3 --output "$3" "$1"
    echo "$2  $3" | sha256sum --check --quiet
}

sudo apt-get update --quiet
sudo apt-get install --yes --quiet libcurl4-openssl-dev binutils-gold

downloads="$(mktemp -d "$RUNNER_TEMP/downloads.XXXXXX")"

fetch "https://download.swift.org/swiftly/linux/swiftly-$SWIFTLY_VERSION-x86_64.tar.gz" "$SWIFTLY_SHA256" \
    "$downloads/swiftly.tar.gz"
mkdir "$downloads/swiftly"
tar -xzf "$downloads/swiftly.tar.gz" -C "$downloads/swiftly" swiftly
"$downloads/swiftly/swiftly" init --assume-yes --skip-install --quiet-shell-followup
source "$HOME/.local/share/swiftly/env.sh"

fetch "https://github.com/skiptools/skip/releases/download/$SKIP_VERSION/skip-linux.zip" "$SKIP_SHA256" \
    "$downloads/skip.zip"
unzip -q "$downloads/skip.zip" -d "$HOME/skip-cli"
export PATH="$HOME/skip-cli/skip.artifactbundle/bin:$PATH"

# Installs the toolchain with swiftly, the SDK with `swift sdk install` and its checksum, and the NDK the SDK needs.
skip android sdk install --plain --version "$SWIFT_VERSION"
swiftly use --assume-yes "$SWIFT_VERSION"

echo "$HOME/skip-cli/skip.artifactbundle/bin" >> "$GITHUB_PATH"
echo "$SWIFTLY_BIN_DIR" >> "$GITHUB_PATH"
echo "SWIFTLY_HOME_DIR=$SWIFTLY_HOME_DIR" >> "$GITHUB_ENV"
echo "SWIFTLY_BIN_DIR=$SWIFTLY_BIN_DIR" >> "$GITHUB_ENV"
