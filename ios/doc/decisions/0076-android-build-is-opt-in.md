# 0076. The shared packages build for Android only when `KEEP_ANDROID=1`, with OpenCombine standing in for Combine (2026-12-20)

Status: Accepted (KEEP-129). Temporary: ends with a no-go in KEEP-113. OpenCombine's part ended with KEEP-136 (ADR 0074): no package imports Combine or OpenCombine.

**Decision:**
- Each shared package the Android app uses has a block at the end of `Package.swift` that adds the Skip
  packages, the `skipstone` plugin and the Android-only dependencies when the environment has
  `KEEP_ANDROID=1`. Only the scripts in `android/scripts/` set it.
- Where Combine is missing, the packages import OpenCombine, so the protocols are the same on both platforms.
  CryptoKit's place was taken by swift-crypto until KEEP-137's shared hashes replaced both (ADR 0081).

**Why:** the iOS app, its Fastlane lanes and Xcode Cloud resolve and build exactly what they did before,
without knowing that Android exists.

**Rejected alternatives:**
- *Skip's `SKIP_ZERO=1` switch (opt-out):* Xcode, Fastlane and Xcode Cloud would each have to set it, or they
  resolve the Skip packages and run the plugin.
- *Unconditional Skip dependencies:* changes iOS resolution and adds plugin trust to CI.
- *Leaving the publisher members out on Android:* the protocols would differ, and fake repositories
  (KEEP-132) would need their own streams.
- *Moving the repository streams off Combine first (KEEP-133):* a large refactor before the go/no-go.

**Consequence:**
- A plain `skip` or `gradle` command without the variable fails to build the shared packages for Android;
  so does Android Studio unless it is started with the variable set.
- OpenCombine had its last release in 2023. It builds with Swift 6.4.2 today.
- An Android build rewrites the packages' tracked `Package.resolved`; the scripts restore them.
