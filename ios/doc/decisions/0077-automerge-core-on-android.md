# 0077. Automerge on Android: upstream automerge-swift with a 3-line patch and its Rust core built locally per ABI (2026-12-21)

Status: Accepted (KEEP-130). Temporary like ADR 0075/0076: ends with a no-go in KEEP-113, or when automerge-swift
ships an Android build.

**Decision:**
- The Android build uses automerge-swift at the revision the iOS app resolves (`Package.resolved`), from a checkout in
  `android/automerge/` (ignored by git). `android/patches/automerge-swift-android.patch` adds a binary target
  `automergeFFIAndroid` (module `automergeFFI`) for `.android` next to the Apple XCFramework.
- `android/scripts/build-automerge.sh` checks out and patches that revision, builds `rust/` with cargo-ndk for every ABI
  the app ships (arm64-v8a, armeabi-v7a, x86_64; API 28) against upstream's `Cargo.lock`, with a pinned Rust toolchain
  and the NDK of the Swift Android SDK, and packs the libraries into a per-triple static-library artifact bundle
  (SwiftPM, SE-0482). Each machine runs it once and after an automerge-swift update; the Android scripts stop without it.
- AutomergeStore's manifest takes automerge-swift from that checkout when `KEEP_ANDROID=1` (ADR 0076) and from the
  release URL otherwise, so iOS resolves exactly what it did.
- `CrossPlatformRoundTripTests` (AutomergeStoreTests) run on both platforms against two committed fixtures: a space file
  written by the iOS build and the same file edited by the Android build on the emulator. They are recorded again
  only when the document code or its format changes (the test's documentation says how).

**Why:** automerge-swift ships its Rust core only as an Apple XCFramework, and its Android build fails on Swift Package
Index. Without Automerge, Skip gives Android no shared sync document, its main benefit over Flutter (KEEP-113). The
core builds unchanged for Android; only the Swift package needs to know where the library is.

**Rejected alternatives:**
- *Upstream's systemLibrary path with `-L` per ABI:* lld stops at a wrong-ABI archive on the search path instead of
  skipping it, and SwiftPM has no per-triple linker condition. The artifact bundle picks the library by triple.
- *A public fork of automerge-swift:* publishes a repository for a 3-line change while the spike may end in a no-go.
- *A copy of automerge-swift in this repository:* large, and it drifts from upstream.
- *Committed prebuilt libraries or a CI build:* about 95 MB of archives per version in git history; there is no CI on
  `skip` (ADR 0075). Revisit with KEEP-139 (Android build in CI).
- *automerge-java (JNI) through a Kotlin bridge:* the document code (reader, diff writer, tombstones, change extraction,
  incremental saves) would be written again in Kotlin and kept in step with the Swift one.

**Consequence:**
- A new Android machine needs rustup (Homebrew), cargo-ndk and the Swift Android SDK, then runs
  `build-automerge.sh` (about a minute); `android/README.md` has the steps.
- An automerge-swift update on iOS changes the pinned revision: run the script again. If the patch no longer applies,
  it stops and the patch is updated by hand.
- Size: AutomergeStore with automerge-swift and the core adds about 5.6 MB (arm64-v8a, stripped) to the app's native
  library, about 2.2 MB compressed per ABI.
- In skipstone modules `UserDefaults` is Skip's SharedPreferences bridge, which needs the JVM; `skip android test`
  doesn't start one. Code under test takes a `UserDefaultsStorageProtocol` instead of reaching `UserDefaults.standard`.
- Upstream has no Android issue yet (#201 "Linux Support" is open); offering this patch there is left to the owner.
