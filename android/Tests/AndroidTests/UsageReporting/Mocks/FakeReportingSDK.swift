import Foundation
import UsageReporting

/// Records the calls in order, and can fail each kind of them.
final class FakeReportingSDK: ReportingSDK, @unchecked Sendable {
    enum Call: Equatable {
        case start
        case collection(Bool)
        case discardUnsentData
        case deleteStoredData
        case event(String, [String: String])
        case error(ErrorReport)
    }

    var hasConfiguration = true
    var failing: (Call) -> Bool = { _ in false }
    private(set) var calls: [Call] = []

    func start() throws { try add(.start) }
    func setCollectionEnabled(_ enabled: Bool) throws { try add(.collection(enabled)) }
    func discardUnsentData() throws { try add(.discardUnsentData) }
    func deleteStoredData() throws { try add(.deleteStoredData) }
    func logEvent(_ name: String, parameters: [String: String]) throws { try add(.event(name, parameters)) }
    func record(_ report: ErrorReport) throws { try add(.error(report)) }

    func forgetCalls() { calls = [] }
}

// MARK: - Private Methods

private extension FakeReportingSDK {
    func add(_ call: Call) throws {
        calls.append(call)
        if failing(call) { throw ReportingSDKError(reason: "test") }
    }
}
