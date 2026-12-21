# Sourced by the Bash scripts next to it (it needs BASH_SOURCE, so not from zsh).

# Turns on the Android part of the shared packages' manifests (ios/Packages).
export KEEP_ANDROID=1
export ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

ANDROID_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$ANDROID_DIR/.." && pwd)"

# AutomergeStore links automerge-swift's Rust core, which build-automerge.sh builds for Android.
if [[ ! -f "$ANDROID_DIR/automerge/automerge-swift/automergeFFI-android.artifactbundle/info.json" ]]; then
    echo "error: the Automerge core for Android is missing: run android/scripts/build-automerge.sh" >&2
    exit 1
fi

# An Android build resolves the Skip packages into the shared packages' tracked Package.resolved files,
# which belong to the iOS build. Save them now and put them back on exit.
RESOLVED_BACKUP="$(mktemp -d)"
(cd "$REPO_DIR" && git ls-files -z 'ios/Packages/*Package.resolved' | xargs -0 tar -cf "$RESOLVED_BACKUP/resolved.tar")
restore_resolved() {
    # Files the build created where none is tracked.
    (cd "$REPO_DIR" && git ls-files -z --others --exclude-standard 'ios/Packages/*Package.resolved' | xargs -0 rm -f)
    tar -xf "$RESOLVED_BACKUP/resolved.tar" -C "$REPO_DIR"
    rm -rf "$RESOLVED_BACKUP"
}
trap restore_resolved EXIT
