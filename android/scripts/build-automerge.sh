#!/bin/bash
# Builds automerge-swift's Rust core (UniFFI) for Android and prepares the checkout the shared packages use there.
#
# automerge-swift ships its core only as an Apple XCFramework. This script:
#   1. checks out automerge-swift at the revision the iOS app resolves (ios/Packages/Services/AutomergeStore/Package.resolved)
#      into android/automerge/automerge-swift (ignored by git),
#   2. applies android/patches/automerge-swift-android.patch (an Android binary target next to the Apple one),
#   3. cross-compiles rust/ for the app's ABIs with cargo-ndk, against upstream's Cargo.lock,
#   4. packs both libraries into automergeFFI-android.artifactbundle, a per-triple static library (SE-0482).
#
# Needs rustup (brew install rustup), cargo-ndk (cargo install --locked cargo-ndk) and the Swift Android SDK, whose NDK
# it uses (ANDROID_NDK_HOME overrides). Usage: android/scripts/build-automerge.sh
set -euo pipefail

RUST_TOOLCHAIN="1.91.1"     # stable Rust that builds upstream's Cargo.lock (automerge 0.7.2, uniffi 0.28.2)
CARGO_NDK_VERSION="4.1.2"
ANDROID_API_LEVEL="28"      # Android/gradle: android.sdk.min, and Skip's default API level
# The ABIs the app ships (Skip's Gradle template). Each: Android ABI, Rust target, Swift triple without the API level.
ABIS=(
    "arm64-v8a:aarch64-linux-android:aarch64-unknown-linux-android"
    "armeabi-v7a:armv7-linux-androideabi:armv7-unknown-linux-android"
    "x86_64:x86_64-linux-android:x86_64-unknown-linux-android"
)
UPSTREAM_URL="https://github.com/automerge/automerge-swift"

ANDROID_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$ANDROID_DIR/.." && pwd)"
CHECKOUT="$ANDROID_DIR/automerge/automerge-swift"
PATCH="$ANDROID_DIR/patches/automerge-swift-android.patch"
BUNDLE="$CHECKOUT/automergeFFI-android.artifactbundle"

fail() { echo "error: $*" >&2; exit 1; }

# The revision the iOS app uses: every tracked Package.resolved that pins automerge-swift has to agree.
REVISION="$(cd "$REPO_DIR" && git ls-files -z 'ios/*Package.resolved' | xargs -0 python3 -I -c '
import json, sys
revisions = set()
for path in sys.argv[1:]:
    for pin in json.load(open(path)).get("pins", []):
        if pin["identity"] == "automerge-swift":
            revisions.add(pin["state"]["revision"])
if len(revisions) != 1:
    sys.exit("automerge-swift is pinned to %d different revisions in ios/: %s" % (len(revisions), sorted(revisions)))
print(revisions.pop())
')" || fail "could not read the automerge-swift revision from ios/**/Package.resolved"

export PATH="/opt/homebrew/opt/rustup/bin:$HOME/.cargo/bin:$PATH"
command -v rustup >/dev/null || fail "rustup not found: brew install rustup"
command -v cargo-ndk >/dev/null || fail "cargo-ndk not found: cargo install --locked cargo-ndk@$CARGO_NDK_VERSION"
[[ "$(cargo ndk --version)" == "cargo-ndk $CARGO_NDK_VERSION" ]] \
    || echo "warning: $(cargo ndk --version) found, the script was checked with $CARGO_NDK_VERSION" >&2

if [[ -z "${ANDROID_NDK_HOME:-}" ]]; then
    ANDROID_NDK_HOME="$(ls -d "$HOME"/Library/org.swift.swiftpm/swift-sdks/swift-*_android.artifactbundle/swift-android/android-ndk-* 2>/dev/null | sort | tail -1)"
fi
[[ -d "${ANDROID_NDK_HOME:-}" ]] || fail "no Android NDK: install the Swift Android SDK (android/README.md) or set ANDROID_NDK_HOME"
export ANDROID_NDK_HOME

rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal
RUST_TARGETS=()
for abi in "${ABIS[@]}"; do IFS=: read -r _ rust_target _ <<< "$abi"; RUST_TARGETS+=("$rust_target"); done
rustup target add --toolchain "$RUST_TOOLCHAIN" "${RUST_TARGETS[@]}"

echo "▸ automerge-swift at $REVISION"
if [[ ! -d "$CHECKOUT/.git" ]]; then
    mkdir -p "$(dirname "$CHECKOUT")"
    git clone --quiet "$UPSTREAM_URL" "$CHECKOUT"
fi
git -C "$CHECKOUT" cat-file -e "$REVISION^{commit}" 2>/dev/null || git -C "$CHECKOUT" fetch --quiet origin
# Back to the pinned, unpatched state; the Rust build folder (rust/target) is kept as a cache.
git -C "$CHECKOUT" checkout --quiet --force "$REVISION"
git -C "$CHECKOUT" clean --quiet -fdx --exclude=/rust/target --exclude=/.build
git -C "$CHECKOUT" apply "$PATCH" || fail "the patch doesn't apply to automerge-swift $REVISION: update $PATCH"

echo "▸ Rust core for ${#ABIS[@]} ABIs (API $ANDROID_API_LEVEL)"
TARGET_FLAGS=()
for abi in "${ABIS[@]}"; do TARGET_FLAGS+=(-t "${abi%%:*}"); done
(cd "$CHECKOUT/rust" && cargo "+$RUST_TOOLCHAIN" ndk "${TARGET_FLAGS[@]}" --platform "$ANDROID_API_LEVEL" \
    build --locked --release --lib)

echo "▸ $BUNDLE"
mkdir -p "$BUNDLE/include"
cp "$CHECKOUT/Sources/_CAutomergeUniffi/include/automergeFFI.h" "$BUNDLE/include/"
cat > "$BUNDLE/include/module.modulemap" <<'EOF'
module automergeFFI {
    header "automergeFFI.h"
    export *
}
EOF
VARIANTS=""
for abi in "${ABIS[@]}"; do
    IFS=: read -r name rust_target swift_triple <<< "$abi"
    mkdir -p "$BUNDLE/$name"
    cp "$CHECKOUT/rust/target/$rust_target/release/libuniffi_automerge.a" "$BUNDLE/$name/"
    VARIANTS+="${VARIANTS:+,}
        {
          \"path\": \"$name/libuniffi_automerge.a\",
          \"supportedTriples\": [\"$swift_triple\"],
          \"staticLibraryMetadata\": { \"headerPaths\": [\"include\"], \"moduleMapPath\": \"include/module.modulemap\" }
        }"
done
cat > "$BUNDLE/info.json" <<EOF
{
  "schemaVersion": "1.0",
  "artifacts": {
    "automergeFFIAndroid": {
      "type": "staticLibrary",
      "version": "$REVISION",
      "variants": [$VARIANTS
      ]
    }
  }
}
EOF

ls -l "$BUNDLE"/*/libuniffi_automerge.a
echo "Done. The shared packages link it when built through android/scripts/ (KEEP_ANDROID=1)."
