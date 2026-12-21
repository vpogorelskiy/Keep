#!/bin/bash
# Builds automerge-swift's Rust core (UniFFI) for Android into a machine-wide cache and prints the patched package's path.
#
# automerge-swift ships its core only as an Apple XCFramework. This script takes automerge-swift at the revision the
# iOS app resolves (every tracked ios/**/Package.resolved has to agree), applies android/patches/automerge-swift-android.patch
# (an Android binary target next to the Apple one), cross-compiles rust/ for the app's ABIs with cargo-ndk against
# upstream's Cargo.lock, and packs the libraries into automergeFFI-android.artifactbundle, a per-triple static library
# (SE-0482). ADR 0077.
#
# The result is shared by every worktree: ~/Library/Caches/Keep-automerge/<key>/automerge-swift (KEEP_AUTOMERGE_CACHE
# overrides the folder). The key is the revision plus a hash of this script, the patch and the NDK revision, so a change
# to anything that goes into the build makes a new key. A finished key is read-only and never changes; building and
# pruning take one machine-wide lock, so a second build waits for the first and then reuses its result.
#
# Usage (android/scripts/env.sh runs the first form, so the Android scripts build the core on demand):
#   build-automerge.sh          build the current key if it's missing, print the package path on stdout
#   build-automerge.sh --key    print the current key, build nothing
#   build-automerge.sh --local  build a writable git checkout in android/automerge/automerge-swift instead (patch work,
#                               upstream's own tests); the Android scripts use it with KEEP_AUTOMERGE_PATH=<printed path>
#   build-automerge.sh --prune  delete the cached keys that no worktree of this repo uses
#
# Needs rustup (brew install rustup), cargo-ndk (cargo install --locked cargo-ndk) and the Swift Android SDK, whose NDK
# it uses (ANDROID_NDK_HOME overrides).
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

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
ANDROID_DIR="$(cd "$(dirname "$SCRIPT")/.." && pwd)"
REPO_DIR="$(cd "$ANDROID_DIR/.." && pwd)"
PATCH="$ANDROID_DIR/patches/automerge-swift-android.patch"
LOCAL_CHECKOUT="$ANDROID_DIR/automerge/automerge-swift"
if [[ -n "${KEEP_AUTOMERGE_CACHE:-}" ]]; then
    CACHE="$KEEP_AUTOMERGE_CACHE"
elif [[ "$(uname)" == "Darwin" ]]; then
    CACHE="$HOME/Library/Caches/Keep-automerge"
else
    CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/Keep-automerge"
fi
MIRROR="$CACHE/upstream.git"     # a mirror clone of automerge-swift, so a new key doesn't clone it again

fail() { echo "error: $*" >&2; exit 1; }

MODE="${1:-build}"
case "$MODE" in
    build | --key | --local | --prune | __build | __local | __prune) ;;
    *) fail "usage: $(basename "$SCRIPT") [--key | --local | --prune]" ;;
esac

if [[ -z "${ANDROID_NDK_HOME:-}" ]]; then
    ANDROID_NDK_HOME="$(ls -d "$HOME"/Library/org.swift.swiftpm/swift-sdks/swift-*_android.artifactbundle/swift-android/android-ndk-* 2>/dev/null | sort | tail -1 || true)"
fi
[[ -d "${ANDROID_NDK_HOME:-}" ]] || fail "no Android NDK: install the Swift Android SDK (android/README.md) or set ANDROID_NDK_HOME"
export ANDROID_NDK_HOME
NDK_REVISION="$(sed -n 's/^Pkg.Revision *= *//p' "$ANDROID_NDK_HOME/source.properties" 2>/dev/null || true)"
NDK_REVISION="${NDK_REVISION:-$ANDROID_NDK_HOME}"

# The revision the iOS app uses, and the cache key: the revision plus a hash of everything else the build depends on.
KEY_INFO="$(python3 -I - "$REPO_DIR" "$SCRIPT" "$PATCH" "$NDK_REVISION" <<'EOF'
import hashlib, json, subprocess, sys
repo, script, patch, ndk = sys.argv[1:]
listed = subprocess.run(["git", "-C", repo, "ls-files", "-z", "ios/*Package.resolved"],
                        check=True, capture_output=True).stdout.decode().split("\0")
revisions = set()
for path in filter(None, listed):
    with open(f"{repo}/{path}") as resolved:
        for pin in json.load(resolved).get("pins", []):
            if pin["identity"] == "automerge-swift":
                revisions.add(pin["state"]["revision"])
if len(revisions) != 1:
    sys.exit("automerge-swift is pinned to %d different revisions in ios/: %s" % (len(revisions), sorted(revisions)))
revision = revisions.pop()
inputs = hashlib.sha256()
for path in (script, patch):
    with open(path, "rb") as file:
        inputs.update(hashlib.sha256(file.read()).digest())
inputs.update(hashlib.sha256(ndk.encode()).digest())
print(revision, "%s-%s" % (revision[:12], inputs.hexdigest()[:12]))
EOF
)" || fail "could not read the automerge-swift revision from ios/**/Package.resolved"
read -r REVISION KEY <<< "$KEY_INFO"
PACKAGE="$CACHE/$KEY/automerge-swift"    # SwiftPM names a path package after its folder: it has to stay automerge-swift

published() { [[ -f "$PACKAGE/automergeFFI-android.artifactbundle/info.json" ]]; }

# Runs this script again in mode "$1" while holding the cache's lock. flock is released by the kernel when the
# holder exits, so a build that dies leaves no stale lock behind.
with_lock() {
    mkdir -p "$CACHE"
    exec python3 -I -c '
import fcntl, os, sys
lock = open(sys.argv[1], "w")
os.set_inheritable(lock.fileno(), True)
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    print("▸ waiting for another build of the Automerge core to finish", file=sys.stderr)
    fcntl.flock(lock, fcntl.LOCK_EX)
os.execvp("bash", ["bash"] + sys.argv[2:])
' "$CACHE/.lock" "$SCRIPT" "$1"
}

# Removes what a build that died left behind. Only under the lock.
remove_temporary() {
    local dir
    for dir in "$CACHE"/.tmp-* "$MIRROR.partial"; do
        [[ -e "$dir" ]] || continue
        chmod -R u+w "$dir"
        rm -rf "$dir"
    done
}

prepare_tools() {
    export PATH="/opt/homebrew/opt/rustup/bin:$HOME/.cargo/bin:$PATH"
    command -v rustup >/dev/null || fail "rustup not found: brew install rustup"
    command -v cargo-ndk >/dev/null || fail "cargo-ndk not found: cargo install --locked cargo-ndk@$CARGO_NDK_VERSION"
    [[ "$(cargo ndk --version)" == "cargo-ndk $CARGO_NDK_VERSION" ]] \
        || echo "warning: $(cargo ndk --version) found, the script was checked with $CARGO_NDK_VERSION" >&2
    rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal
    local abi rust_target targets=()
    for abi in "${ABIS[@]}"; do IFS=: read -r _ rust_target _ <<< "$abi"; targets+=("$rust_target"); done
    rustup target add --toolchain "$RUST_TOOLCHAIN" "${targets[@]}"
}

# Afterwards the mirror has REVISION. Only under the lock.
update_mirror() {
    if [[ ! -d "$MIRROR" ]]; then
        git clone --quiet --mirror "$UPSTREAM_URL" "$MIRROR.partial"
        mv "$MIRROR.partial" "$MIRROR"
    fi
    git --git-dir="$MIRROR" cat-file -e "$REVISION^{commit}" 2>/dev/null || git --git-dir="$MIRROR" fetch --quiet
    git --git-dir="$MIRROR" cat-file -e "$REVISION^{commit}" 2>/dev/null || fail "automerge-swift has no commit $REVISION"
}

# Builds rust/ of the package folder $1 for every ABI into the cargo target folder $2, then writes the bundle.
build_core() {
    local package="$1" target="$2" abi name rust_target swift_triple flags=() variants=""
    local bundle="$package/automergeFFI-android.artifactbundle"
    echo "▸ Rust core for ${#ABIS[@]} ABIs (API $ANDROID_API_LEVEL)"
    for abi in "${ABIS[@]}"; do flags+=(-t "${abi%%:*}"); done
    (cd "$package/rust" && CARGO_TARGET_DIR="$target" cargo "+$RUST_TOOLCHAIN" ndk "${flags[@]}" \
        --platform "$ANDROID_API_LEVEL" build --locked --release --lib)

    echo "▸ $bundle"
    rm -rf "$bundle"
    mkdir -p "$bundle/include"
    cp "$package/Sources/_CAutomergeUniffi/include/automergeFFI.h" "$bundle/include/"
    cat > "$bundle/include/module.modulemap" <<'EOF'
module automergeFFI {
    header "automergeFFI.h"
    export *
}
EOF
    for abi in "${ABIS[@]}"; do
        IFS=: read -r name rust_target swift_triple <<< "$abi"
        mkdir -p "$bundle/$name"
        cp "$target/$rust_target/release/libuniffi_automerge.a" "$bundle/$name/"
        variants+="${variants:+,}
        {
          \"path\": \"$name/libuniffi_automerge.a\",
          \"supportedTriples\": [\"$swift_triple\"],
          \"staticLibraryMetadata\": { \"headerPaths\": [\"include\"], \"moduleMapPath\": \"include/module.modulemap\" }
        }"
    done
    # Written last: it marks a finished bundle.
    cat > "$bundle/info.json" <<EOF
{
  "schemaVersion": "1.0",
  "artifacts": {
    "automergeFFIAndroid": {
      "type": "staticLibrary",
      "version": "$REVISION",
      "variants": [$variants
      ]
    }
  }
}
EOF
    ls -l "$bundle"/*/libuniffi_automerge.a
}

case "$MODE" in
    --key)
        echo "$KEY"
        ;;

    build)
        if published; then echo "$PACKAGE"; exit 0; fi
        with_lock __build
        ;;

    __build)
        # Another build may have finished it while this one waited for the lock.
        if published; then echo "$PACKAGE"; exit 0; fi
        {
            remove_temporary
            prepare_tools
            echo "▸ automerge-swift at $REVISION into $CACHE/$KEY"
            update_mirror
            tmp="$CACHE/.tmp-$KEY-$$"
            mkdir -p "$tmp/automerge-swift"
            git --git-dir="$MIRROR" archive "$REVISION" | tar -x -C "$tmp/automerge-swift"
            # git apply works relative to a repository's top, so the copy gets one of its own while it's patched.
            git -C "$tmp/automerge-swift" init --quiet
            git -C "$tmp/automerge-swift" apply "$PATCH" \
                || fail "the patch doesn't apply to automerge-swift $REVISION: update $PATCH (try it with --local)"
            rm -rf "$tmp/automerge-swift/.git"
            build_core "$tmp/automerge-swift" "$tmp/cargo-target"
            rm -rf "$tmp/cargo-target"
            # Publish: read-only, then one rename, so other builds see either nothing or the finished key.
            chmod -R a-w "$tmp/automerge-swift"
            mv "$tmp" "$CACHE/$KEY"
            chmod a-w "$CACHE/$KEY"
            echo "Done: $PACKAGE"
        } >&2
        echo "$PACKAGE"
        ;;

    --local)
        with_lock __local
        ;;

    __local)
        {
            prepare_tools
            echo "▸ automerge-swift at $REVISION into $LOCAL_CHECKOUT (writable)"
            update_mirror
            if [[ ! -d "$LOCAL_CHECKOUT/.git" ]]; then
                mkdir -p "$(dirname "$LOCAL_CHECKOUT")"
                git clone --quiet "$MIRROR" "$LOCAL_CHECKOUT"
            fi
            git -C "$LOCAL_CHECKOUT" cat-file -e "$REVISION^{commit}" 2>/dev/null || git -C "$LOCAL_CHECKOUT" fetch --quiet origin
            # Back to the pinned, unpatched state; the Rust build folder (rust/target) is kept as a cache.
            git -C "$LOCAL_CHECKOUT" checkout --quiet --force "$REVISION"
            git -C "$LOCAL_CHECKOUT" clean --quiet -fdx --exclude=/rust/target --exclude=/.build
            git -C "$LOCAL_CHECKOUT" apply "$PATCH" || fail "the patch doesn't apply to automerge-swift $REVISION: update $PATCH"
            build_core "$LOCAL_CHECKOUT" "$LOCAL_CHECKOUT/rust/target"
            echo "Done. Build with it: KEEP_AUTOMERGE_PATH=$LOCAL_CHECKOUT android/scripts/<script>"
        } >&2
        echo "$LOCAL_CHECKOUT"
        ;;

    --prune)
        with_lock __prune
        ;;

    __prune)
        shopt -s nullglob
        remove_temporary
        # The keys the worktrees resolve to now, each from its own copy of this script (older copies have no --key).
        used=" "
        while read -r line; do
            [[ "$line" == "worktree "* ]] || continue
            script="${line#worktree }/android/scripts/build-automerge.sh"
            [[ -f "$script" ]] && grep -q -- "--key)" "$script" || continue
            key="$(bash "$script" --key 2>/dev/null)" && used+="$key "
        done < <(git -C "$REPO_DIR" worktree list --porcelain)
        for dir in "$CACHE"/*/; do
            key="$(basename "$dir")"
            [[ "$key" == "upstream.git" || "$used" == *" $key "* ]] && continue
            chmod -R u+w "$dir"
            rm -rf "$dir"
            echo "removed $key"
        done
        echo "kept:${used% }"
        ;;
esac
