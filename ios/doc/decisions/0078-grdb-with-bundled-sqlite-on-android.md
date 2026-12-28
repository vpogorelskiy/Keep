# 0078. SQLiteStore on Android: GRDB at the iOS app's revision, patched to compile its own SQLite (2026-12-21)

Status: Accepted (KEEP-131). Temporary like ADR 0075–0077: ends with a no-go in KEEP-113, or when GRDB can take a
bundled SQLite without a patch (package traits, which wait for Xcode).

**Decision:**
- The Android build uses GRDB at the revision the iOS app resolves. `android/patches/grdb-android.patch` changes only
  GRDB's manifest and adds a module map: the `GRDBSQLite` systemLibrary becomes a C target of the same name that
  compiles the official SQLite amalgamation with FTS5 and the snapshot API. No GRDB Swift file changes.
- `android/scripts/prepare-grdb.sh` fetches that revision and the amalgamation (SQLite 3.55.0, version and SHA3-256
  pinned in the script) into `~/Library/Caches/Keep-grdb/<key>/`, shared by every worktree. The key is the revision
  plus a hash of the script and the patch. `android/scripts/env.sh` passes the path as `KEEP_GRDB_PATH`.
- SQLiteStore's manifest takes GRDB from that path when `KEEP_ANDROID=1` (ADR 0076) and from the release URL
  otherwise. iOS keeps the system SQLite (ADR 0039).

**Why:** Android's NDK and the Swift Android SDK ship neither `sqlite3.h` nor a library to link, and the store needs
FTS5 with the trigram tokenizer. The local store (ADR 0039) then works unchanged on both platforms.

**Checked (2026-12-21):** SQLiteStore's tests pass on an API 34 arm64 emulator (370, the opt-in rebuild benchmark
skipped), search included. Inside the app process `sqlite_version()` is 3.55.0 with FTS5, so Android's own SQLite
doesn't take the bundled one's place. x86_64 and armeabi-v7a build but weren't run.

**Size:** SQLiteStore with GRDB and SQLite adds 4.9 MB to `libKeep.so` on arm64-v8a (stripped; 2.1 MB gzipped),
4.6 MB on armeabi-v7a and 5.1 MB on x86_64. SQLite itself is about 1.0 MB of it (arm64-v8a code and data).

**Rejected alternatives:**
- *Prebuilt static SQLite with `-I`/`-L` flags:* flags per ABI in two build systems, and lld stops at a wrong-ABI
  archive on the search path (ADR 0077).
- *A public fork of GRDB:* publishes a repository for a manifest change while the spike may end in a no-go.
- *skiptools/swift-sqlcipher:* brings an encryption layer the app doesn't use and still needs a GRDB patch.
- *swiftlang/swift-toolchain-sqlite:* builds without FTS5 and still needs a GRDB patch.
- *The amalgamation committed to the repository:* about 9 MB per version in git history.
- *A SkipSQL rewrite of SQLiteStore:* the fallback if GRDB hadn't built; it did.

**Consequence:**
- A GRDB update on iOS makes a new key; if the patch no longer applies, the script stops and the patch is updated
  by hand.
- SQLite on Android is updated by hand, in the script and in `LocalStoreTests`, and differs from the iOS system
  version. A schema or query must work on the oldest iOS SQLite the app supports (3.43.2).
- The first Android build needs network access to github.com and sqlite.org.
- Code using Combine needs an Android stand-in where OpenCombine or GRDB lack the API (`android/AGENTS.md`).

## Update (2026-12-28, KEEP-136): no Combine

No package uses Combine any more (ADR 0074), so no Android stand-in for it is needed. The last consequence above no
longer applies.
