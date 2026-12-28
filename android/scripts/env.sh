# Sourced by the Bash scripts next to it (it needs BASH_SOURCE, so not from zsh).

# Turns on the Android part of the shared packages' manifests (ios/Packages).
export KEEP_ANDROID=1
export ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

# Both the Swift build (skip android build) and the Android Gradle plugin (stripping the .so files) need an NDK. The only
# one on a machine with just the Swift Android SDK is the one inside it (set ANDROID_NDK_HOME to use another). Without it
# `swift build --swift-sdk ...-android28` fails with "No Android NDK is installed at any of the standard locations".
source "$(dirname "${BASH_SOURCE[0]}")/find-ndk.sh"
if [[ ! -d "${ANDROID_NDK_HOME:-}" ]]; then
    echo "error: no Android NDK: install the Swift Android SDK (android/README.md) or set ANDROID_NDK_HOME" >&2
    exit 1
fi
export ANDROID_NDK_HOME

ANDROID_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$ANDROID_DIR/.." && pwd)"

# AutomergeStore links automerge-swift's Rust core for Android. build-automerge.sh builds it once per machine into a
# shared cache (on the first run, about a minute) and prints the package's path; AutomergeStore's Package.swift reads
# it from KEEP_AUTOMERGE_PATH. Set KEEP_AUTOMERGE_PATH yourself to use another build (build-automerge.sh --local).
if [[ -z "${KEEP_AUTOMERGE_PATH:-}" ]]; then
    KEEP_AUTOMERGE_PATH="$("$ANDROID_DIR/scripts/build-automerge.sh")" || {
        echo "error: couldn't build the Automerge core for Android (android/scripts/build-automerge.sh)" >&2
        exit 1
    }
fi
if [[ ! -f "$KEEP_AUTOMERGE_PATH/automergeFFI-android.artifactbundle/info.json" ]]; then
    echo "error: KEEP_AUTOMERGE_PATH ($KEEP_AUTOMERGE_PATH) has no Automerge core for Android: run android/scripts/build-automerge.sh" >&2
    exit 1
fi
export KEEP_AUTOMERGE_PATH

# SQLiteStore builds GRDB with a bundled SQLite for Android. prepare-grdb.sh puts it into a shared cache and prints
# the package's path; SQLiteStore's Package.swift reads it from KEEP_GRDB_PATH.
if [[ -z "${KEEP_GRDB_PATH:-}" ]]; then
    KEEP_GRDB_PATH="$("$ANDROID_DIR/scripts/prepare-grdb.sh")" || {
        echo "error: couldn't prepare GRDB for Android (android/scripts/prepare-grdb.sh)" >&2
        exit 1
    }
fi
if [[ ! -f "$KEEP_GRDB_PATH/Sources/GRDBSQLiteAndroid/sqlite3.c" ]]; then
    echo "error: KEEP_GRDB_PATH ($KEEP_GRDB_PATH) has no bundled SQLite: run android/scripts/prepare-grdb.sh" >&2
    exit 1
fi
export KEEP_GRDB_PATH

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

# Skip copies the read-only Automerge and GRDB packages into its build folder, and the next build fails to replace the
# copies: it stops, or drops SQLiteStore's JSON resources from the APK. Making the copies writable fixes that; chmod -R
# doesn't follow symlinks, so the shared caches stay read-only.
for outputs in "$ANDROID_DIR/.build/plugins/outputs" "$ANDROID_DIR/SharedPackages/.build/plugins/outputs"; do
    if [[ -d "$outputs" ]]; then
        find "$outputs" -type d \( -name automerge-swift -o -name GRDB.swift \) -path '*Packages*' -prune -exec chmod -R u+w {} +
    fi
done

# The catalogue icons are git-ignored: merge them from ~/.config/keep/icons, as the iOS lanes do (cards only without it).
python3 -I "$REPO_DIR/scripts/merge_icons.py"
