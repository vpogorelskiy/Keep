#!/bin/bash
# Installs the pinned Maestro CLI into a shared cache (once) and prints the path of its `maestro` command.
# Maestro drives the end-to-end tests (android/e2e, ADR 0092). Needs Java 17 or later.
# Updating it: change both pins below; the hash is the one in the release's checksums_sha256.txt.
set -euo pipefail

VERSION="2.14.0"
SHA256="8ec4d45b57d8fe1cabac5063fba93fe8badd1b0768a01918be2c192b28b96500"

if [[ "$(uname)" == Darwin ]]; then
    default_cache="$HOME/Library/Caches/Keep-maestro"
else
    default_cache="$HOME/.cache/Keep-maestro"
fi
home="${KEEP_MAESTRO_CACHE:-$default_cache}/$VERSION"
binary="$home/maestro/bin/maestro"

if [[ ! -x "$binary" ]]; then
    download="$(mktemp -d)"
    trap 'rm -rf "$download"' EXIT
    echo "Downloading Maestro $VERSION" >&2
    curl -fsSL -o "$download/maestro.zip" \
        "https://github.com/mobile-dev-inc/Maestro/releases/download/cli-$VERSION/maestro.zip"
    if command -v sha256sum >/dev/null; then
        actual="$(sha256sum "$download/maestro.zip")"
    else
        actual="$(shasum -a 256 "$download/maestro.zip")"
    fi
    if [[ "${actual%% *}" != "$SHA256" ]]; then
        echo "error: maestro.zip of $VERSION has the wrong checksum: ${actual%% *}" >&2
        exit 1
    fi
    mkdir -p "$home"
    unzip -q -o "$download/maestro.zip" -d "$home"
fi
echo "$binary"
