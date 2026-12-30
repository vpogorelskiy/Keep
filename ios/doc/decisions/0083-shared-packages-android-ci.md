# 0083. The shared packages build for Android through one umbrella package, checked by GitHub Actions (2026-12-28)

Status: Accepted (KEEP-139). Part of the Android plan (ADR 0080, milestone m-8). Amends ADR 0075: `skip` has CI for Android.
Amended by ADR 0087 (2026-12-30): the umbrella is the target `SharedPackages` of `android/Package.swift`, with one
`Package.resolved`; the shared packages are in `shared/Packages`, and every one of them except the Support packages has an
Android part.

**Decision:**
- **Every shared package has an Android part:** all Core and `*Api` packages, StorageApi, SQLiteStore, AutomergeStore.
  That is the `KEEP_ANDROID` block (ADR 0076) with the skipstone plugin, and `Skip/skip.yml`. A package that mixes
  both worlds builds one target (`AppLockApi` of AppLock) or a part of itself (Transactions). The iOS-only packages and
  why are in `android/README.md`.
- **One umbrella package builds them all.** `android/SharedPackages` depends on every Android product and has no code;
  `android/scripts/build-packages.sh` builds it, locally and in CI. Its `Package.resolved` holds the app's pins.
- **CI is GitHub Actions on `ubuntu-24.04`** (`.github/workflows/android.yml`), on PRs into `skip` and on pushes to it,
  when a path the build reads changed. One job builds arm64-v8a and armeabi-v7a, a parallel one builds x86_64 and runs
  the tests of CoreDomain, CoreUtilities, SQLiteStore and AutomergeStore on an API 34 emulator. Tools, actions and SDKs
  are pinned, the token only reads, and there are no secrets. The Automerge core and GRDB are cached under the same keys
  as on a Mac.
- **Lint keeps it so.** `check_module_graph.py` fails when a shared package lacks its Android part, an Android target
  depends on something without one, a Skip dependency leaves the gated block, or the umbrella misses a package.
- **The app's APK isn't built in CI yet.** The umbrella covers the shared code; KEEP-140 adds the APK with the real shell.

**Why:** the Android build broke unnoticed whenever shared code changed on iOS. Building the packages one by one fails
with "no such module 'SwiftUI'" for Icons every time and for CategoriesApi at random (KEEP-196): Skip renames that module
for the root package only. In one graph under the umbrella they build.

The repository is public, so GitHub's standard runners are free, and Linux ones have the KVM an emulator needs. Pushes to
`skip` run it too because a PR can restore only its own caches and those of its base branch, and because two PRs can pass
apart and fail together.

**Rejected alternatives:**
- *A build per package:* compiles the same dependencies again each time, and is flaky as above.
- *Xcode Cloud:* it can't run an Android emulator and would use the iOS app's hours.
- *GitHub's macOS runners:* the Apple-silicon ones can't run an emulator (no nested virtualization).
- *A self-hosted Mac:* a public repository would run strangers' PR code on it.
- *A path list of only the Android packages:* saves free minutes and goes stale.
- *Retrying failed tests:* hides a flaky test.

**Consequence:**
- A run takes 10 to 14 minutes with the caches, up to 19 without them. Nothing requires it to pass: whoever merges looks at it.
- New shared packages need the Android part from the start. An external dependency of one needs an Android build and an
  entry in `ANDROID_EXTERNAL`.
- A Skip update changes `android/Package.resolved`, `android/SharedPackages/Package.resolved` and the version in
  `android/scripts/ci-setup.sh` together. Nothing checks that they agree.
- armeabi-v7a is only compiled: no test runs on it.
