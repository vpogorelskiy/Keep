import UsageReporting

/// Firebase as `AndroidAnalyticsService` uses it (ADR 0093).
final class FirebaseReportingSDK: ReportingSDK {
    // MARK: - Public Variables

    var hasConfiguration: Bool { bridge.hasConfiguration() }

    // MARK: - Public Methods

    func start() throws {
        try check(bridge.start())
    }

    func setCollectionEnabled(_ enabled: Bool) throws {
        try check(bridge.setCollectionEnabled(enabled))
    }

    func discardUnsentData() throws {
        try check(bridge.discardUnsentData())
    }

    func deleteStoredData() throws {
        try check(bridge.deleteStoredData())
    }

    func logEvent(
        _ name: String,
        parameters: [String: String]
    ) throws {
        try check(bridge.logEvent(name, parameters: parameters))
    }

    func record(_ report: ErrorReport) throws {
        try check(bridge.recordError(report.domain, code: Int64(report.code), metadata: report.metadata))
    }

    // MARK: - Private Variables

    private let bridge = FirebaseBridge()
}

// MARK: - Private Methods

private extension FirebaseReportingSDK {
    func check(_ failure: String?) throws {
        if let failure { throw ReportingSDKError(reason: failure) }
    }
}
