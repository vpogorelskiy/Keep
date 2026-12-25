# Sourced by env.sh and build-automerge.sh: sets ANDROID_NDK_HOME, unless it is set, to the NDK that
# `skip android sdk install` put inside the Swift Android SDK. SwiftPM keeps its SDKs in ~/Library/org.swift.swiftpm on
# macOS, and in ~/.swiftpm or ~/.config/swiftpm on Linux. Empty when there is none.
if [[ -z "${ANDROID_NDK_HOME:-}" ]]; then
    ANDROID_NDK_HOME="$(ls -d "$HOME"/{Library/org.swift.swiftpm,.swiftpm,.config/swiftpm}/swift-sdks/swift-*_android.artifactbundle/swift-android/android-ndk-* 2>/dev/null | sort | tail -1 || true)"
fi
