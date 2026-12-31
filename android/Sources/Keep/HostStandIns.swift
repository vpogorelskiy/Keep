#if !os(Android)
import Foundation

// The Android build also compiles this module for iOS, where the Kotlin classes (`#if SKIP`) don't
// exist. Nothing runs there.

final class DocumentResult: Sendable {
    let failure: String? = "unavailable"
    let message = "Only on Android"
    let contents: Data? = nil
    let name: String? = nil
    let modified: Int64 = -1
    let size: Int64 = -1
    let isWritable = false
}

final class DocumentResolver: Sendable {
    func metadata(_ address: String) -> DocumentResult { DocumentResult() }
    func read(_ address: String) -> DocumentResult { DocumentResult() }
    func write(_ address: String, contents: Data) -> DocumentResult { DocumentResult() }
    func hasPersistedAccess(_ address: String) -> Bool { false }
    func persistAccess(_ address: String) -> DocumentResult { DocumentResult() }
    func releaseAccess(_ address: String) -> DocumentResult { DocumentResult() }
    func observe(_ address: String, onChange: @escaping () -> Void) -> DocumentResult { DocumentResult() }
    func stopObserving() {}
}

final class NetworkMonitor: Sendable {
    func start(onChange: @escaping (Bool) -> Void) -> String? { "Only on Android" }
}

final class DocumentPicker: Sendable {
    func open(onResult: @escaping (String?) -> Void) -> String? { "Only on Android" }
    func create(_ name: String, onResult: @escaping (String?) -> Void) -> String? { "Only on Android" }
    func delete(_ address: String) -> String? { "Only on Android" }
}

final class FileSharer: Sendable {
    func share(_ path: String, type: String) -> String? { "Only on Android" }
}

final class LinkOpener: Sendable {
    func open(_ address: String) -> String? { "Only on Android" }
}

final class DeviceOwnerPrompt: Sendable {
    func method() -> String { "" }
    func show(_ reason: String, onResult: @escaping (Int) -> Void) -> String? { "Only on Android" }
    func isScreenOfItsOwn() -> Bool { false }
}

final class InstalledVersion: Sendable {
    func name() -> String { "" }
    func build() -> String { "" }
}

final class AppLanguageSetting: Sendable {
    func current() -> String? { nil }
    func select(_ identifier: String?) {}
}

final class SpeechBridge: Sendable {
    func isMicrophoneAllowed() -> Bool { false }
    func isOnDeviceAvailable() -> Bool { false }
    func isServiceAvailable() -> Bool { false }
    func requestMicrophone(onResult: @escaping (Bool) -> Void) -> String? { "Only on Android" }
    func start(
        _ languageTag: String,
        onDevice: Bool,
        onReady: @escaping () -> Void,
        onLoudness: @escaping (Float) -> Void,
        onPartial: @escaping (String) -> Void,
        onResult: @escaping (String) -> Void,
        onError: @escaping (Int) -> Void
    ) -> String? { "Only on Android" }
    func stop() {}
    func cancel() {}
}

final class FirebaseBridge: Sendable {
    func hasConfiguration() -> Bool { false }
    func start() -> String? { "Only on Android" }
    func setCollectionEnabled(_ enabled: Bool) -> String? { "Only on Android" }
    func discardUnsentData() -> String? { "Only on Android" }
    func deleteStoredData() -> String? { "Only on Android" }
    func logEvent(_ name: String, parameters: [String: String]) -> String? { "Only on Android" }
    func recordError(_ domain: String, code: Int64, metadata: [String: String]) -> String? { "Only on Android" }
}

final class ReminderBridge: Sendable {
    func timeZone() -> String { TimeZone.current.identifier }
    func setAlarm(_ atMillis: Int64) -> String? { "Only on Android" }
    func cancelAlarm() {}
    func updateChannel(_ name: String) {}
    func post(_ identifier: String, text: String, ruleId: String, day: String) -> String? { "Only on Android" }
    func isGranted() -> Bool { false }
    func isTurnedOff() -> Bool { false }
    func wasAsked() -> Bool { false }
    func request(onResult: @escaping (Int) -> Void) -> String? { "Only on Android" }
}
#endif
