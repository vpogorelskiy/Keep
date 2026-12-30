#!/bin/bash
# Prepares GRDB with a bundled SQLite for Android in a machine-wide cache and prints the patched package's path.
#
# GRDB takes SQLite from the system, and Android's NDK has neither its header nor a library to link. This script takes
# GRDB at the revision the iOS app resolves (every tracked Package.resolved in ios/ and shared/ has to agree), applies
# android/patches/grdb-android.patch (GRDBSQLite becomes a C target) and puts the official SQLite amalgamation, pinned
# below, into that target. SwiftPM compiles it with the rest of the build. ADR 0078.
#
# The result is shared by every worktree: ~/Library/Caches/Keep-grdb/<key>/GRDB.swift (KEEP_GRDB_CACHE overrides the
# folder). The key is the revision plus a hash of this script and the patch, so a change to anything that goes into the
# package makes a new key. A finished key is read-only and never changes; a key is built under one machine-wide lock.
# Delete the folder to reclaim the space.
#
# Usage (android/scripts/env.sh runs it, so the Android scripts prepare the package on demand):
#   prepare-grdb.sh          prepare the current key if it's missing, print the package path on stdout
#   prepare-grdb.sh --key    print the current key, prepare nothing (CI caches the folder under it)
set -euo pipefail

# To update SQLite: the version's row in the product list in the source of https://sqlite.org/download.html.
SQLITE_VERSION="3.55.0"
SQLITE_PATH="2026/sqlite-amalgamation-3550000.zip"
SQLITE_SHA3="d1ae05ff834bde94ce8d795034d3727ea12fae09711b96703539ba580b824214"
UPSTREAM_URL="https://github.com/groue/GRDB.swift"

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
ANDROID_DIR="$(cd "$(dirname "$SCRIPT")/.." && pwd)"
REPO_DIR="$(cd "$ANDROID_DIR/.." && pwd)"
PATCH="$ANDROID_DIR/patches/grdb-android.patch"
if [[ -n "${KEEP_GRDB_CACHE:-}" ]]; then
    CACHE="$KEEP_GRDB_CACHE"
elif [[ "$(uname)" == "Darwin" ]]; then
    CACHE="$HOME/Library/Caches/Keep-grdb"
else
    CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/Keep-grdb"
fi

fail() { echo "error: $*" >&2; exit 1; }

# The revision the iOS app uses, and the cache key.
KEY_INFO="$(python3 -I - "$REPO_DIR" "$SCRIPT" "$PATCH" <<'PY'
import hashlib, json, subprocess, sys
repo, script, patch = sys.argv[1:]
listed = subprocess.run(["git", "-C", repo, "ls-files", "-z", "ios/*Package.resolved", "shared/*Package.resolved"],
                        check=True, capture_output=True).stdout.decode().split("\0")
revisions = set()
for path in filter(None, listed):
    with open(f"{repo}/{path}") as resolved:
        for pin in json.load(resolved).get("pins", []):
            if pin["identity"] == "grdb.swift":
                revisions.add(pin["state"]["revision"])
if len(revisions) != 1:
    sys.exit("GRDB is pinned to %d different revisions in ios/ and shared/: %s" % (len(revisions), sorted(revisions)))
revision = revisions.pop()
inputs = hashlib.sha256()
for path in (script, patch):
    with open(path, "rb") as file:
        inputs.update(hashlib.sha256(file.read()).digest())
print(revision, "%s-%s" % (revision[:12], inputs.hexdigest()[:12]))
PY
)" || fail "could not read the GRDB revision from the Package.resolved files in ios/ and shared/"
read -r REVISION KEY <<< "$KEY_INFO"
if [[ "${1:-}" == "--key" ]]; then echo "$KEY"; exit 0; fi
PACKAGE="$CACHE/$KEY/GRDB.swift"    # SwiftPM names a path package after its folder: it has to stay GRDB.swift
MARKER="$PACKAGE/Sources/GRDBSQLiteAndroid/sqlite3.c"

if [[ -f "$MARKER" ]]; then echo "$PACKAGE"; exit 0; fi

# Run again under the cache's lock. The kernel releases it when the holder exits, so a died run leaves no stale lock.
if [[ "${1:-}" != "__locked" ]]; then
    mkdir -p "$CACHE"
    exec python3 -I -c '
import fcntl, os, sys
lock = open(sys.argv[1], "w")
os.set_inheritable(lock.fileno(), True)
fcntl.flock(lock, fcntl.LOCK_EX)
os.execvp("bash", ["bash", sys.argv[2], "__locked"])
' "$CACHE/.lock" "$SCRIPT"
fi

{
    # What a run that died left behind.
    for dir in "$CACHE"/.tmp-*; do
        if [[ -e "$dir" ]]; then chmod -R u+w "$dir"; rm -rf "$dir"; fi
    done

    echo "▸ GRDB at $REVISION with SQLite $SQLITE_VERSION into $CACHE/$KEY"
    tmp="$CACHE/.tmp-$KEY-$$"
    package="$tmp/GRDB.swift"
    mkdir -p "$package"
    # The one commit, without history. git apply needs the repository too.
    git -C "$package" init --quiet
    git -C "$package" fetch --quiet --depth 1 "$UPSTREAM_URL" "$REVISION" || fail "couldn't fetch GRDB $REVISION"
    git -C "$package" checkout --quiet FETCH_HEAD
    git -C "$package" apply "$PATCH" || fail "the patch doesn't apply to GRDB $REVISION: update $PATCH"
    rm -rf "$package/.git"

    curl --fail --silent --show-error --location --output "$tmp/sqlite.zip" "https://sqlite.org/$SQLITE_PATH" \
        || fail "couldn't download SQLite $SQLITE_VERSION"
    python3 -I - "$tmp/sqlite.zip" "$SQLITE_SHA3" "$package/Sources" <<'PY' || fail "SQLite $SQLITE_VERSION: wrong download"
import hashlib, pathlib, sys, zipfile
archive, expected, sources = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3])
actual = hashlib.sha3_256(pathlib.Path(archive).read_bytes()).hexdigest()
if actual != expected:
    sys.exit(f"SHA3-256 is {actual}, expected {expected}")
target = sources / "GRDBSQLiteAndroid"
with zipfile.ZipFile(archive) as files:
    root = files.namelist()[0].split("/")[0]
    (target / "include" / "sqlite3.h").write_bytes(files.read(f"{root}/sqlite3.h"))
    (target / "sqlite3.c").write_bytes(files.read(f"{root}/sqlite3.c"))
# GRDB's own shim, from the same revision.
(target / "include" / "shim.h").write_bytes((sources / "GRDBSQLite" / "shim.h").read_bytes())
PY
    rm "$tmp/sqlite.zip"

    # Publish: read-only, then one rename, so other builds see either nothing or the finished key.
    chmod -R a-w "$package"
    mv "$tmp" "$CACHE/$KEY"
    chmod a-w "$CACHE/$KEY"
    echo "Done: $PACKAGE"
} >&2
echo "$PACKAGE"
