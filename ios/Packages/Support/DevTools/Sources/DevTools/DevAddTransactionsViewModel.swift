import CoreDomain
import Foundation

/// Developer "Add Transactions" screen: random transactions and fixture loading. The last used
/// values are kept in `UserDefaults` and filled in the next time the screen opens.
@MainActor
final class DevAddTransactionsViewModel: ObservableObject {
    struct AlertContent: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let message: String?

        static func == (lhs: AlertContent, rhs: AlertContent) -> Bool {
            lhs.title == rhs.title && lhs.message == rhs.message
        }
    }

    // MARK: - Public Variables

    @Published var count: Int
    @Published var minValue: String
    @Published var maxValue: String
    @Published var startDate: Date
    @Published var endDate: Date
    @Published var tags: String
    @Published var includeIncomes: Bool
    @Published var includeExpenses: Bool
    @Published var includeTransfers: Bool
    @Published var includeSplits: Bool
    @Published var fixtureName: String
    @Published var alert: AlertContent?
    @Published private(set) var isWorking = false

    var availableFixtures: [String] { FixtureLoader.availableFixtureNames() }

    /// Invalid input doesn't disable Create: tapping it explains what to fix in an alert.
    var canCreate: Bool {
        !isWorking
    }

    var canLoadFixture: Bool {
        !isWorking && !fixtureName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: - Constructors

    init(
        generator: RandomTransactionsGenerating,
        fixtureLoader: FixtureLoading,
        userDefaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.generator = generator
        self.fixtureLoader = fixtureLoader
        self.userDefaults = userDefaults
        let today = now()
        count = (userDefaults.object(forKey: Constants.Keys.count) as? Int) ?? Constants.Defaults.count
        minValue = userDefaults.string(forKey: Constants.Keys.minValue) ?? Constants.Defaults.minValue
        maxValue = userDefaults.string(forKey: Constants.Keys.maxValue) ?? Constants.Defaults.maxValue
        startDate = (userDefaults.object(forKey: Constants.Keys.startDate) as? Date) ?? today
        endDate = (userDefaults.object(forKey: Constants.Keys.endDate) as? Date) ?? today
        tags = userDefaults.string(forKey: Constants.Keys.tags) ?? ""
        includeIncomes = (userDefaults.object(forKey: Constants.Keys.includeIncomes) as? Bool) ?? true
        includeExpenses = (userDefaults.object(forKey: Constants.Keys.includeExpenses) as? Bool) ?? true
        includeTransfers = (userDefaults.object(forKey: Constants.Keys.includeTransfers) as? Bool) ?? true
        includeSplits = userDefaults.bool(forKey: Constants.Keys.includeSplits)
        fixtureName = userDefaults.string(forKey: Constants.Keys.fixtureName) ?? Constants.Defaults.fixtureName
    }

    // MARK: - Public Methods

    func create() async {
        saveValues()
        isWorking = true
        defer { isWorking = false }
        do {
            let added = try await generator.generate(try makeRequest())
            alert = AlertContent(title: "\(added) Transactions added", message: nil)
        } catch {
            alert = AlertContent(title: Constants.errorTitle, message: error.localizedDescription)
        }
    }

    func loadFixture() async {
        saveValues()
        let name = fixtureName.trimmingCharacters(in: .whitespaces)
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await fixtureLoader.load(named: name)
            alert = AlertContent(title: "Fixture '\(name)' loaded", message: result.summary)
        } catch {
            alert = AlertContent(title: Constants.errorTitle, message: error.localizedDescription)
        }
    }

    // MARK: - Private Variables

    private let generator: RandomTransactionsGenerating
    private let fixtureLoader: FixtureLoading
    private let userDefaults: UserDefaults

    private enum Constants {
        enum Keys {
            static let count = "dev.addTransactions.count"
            static let minValue = "dev.addTransactions.minValue"
            static let maxValue = "dev.addTransactions.maxValue"
            static let startDate = "dev.addTransactions.startDate"
            static let endDate = "dev.addTransactions.endDate"
            static let tags = "dev.addTransactions.tags"
            static let includeIncomes = "dev.addTransactions.includeIncomes"
            static let includeExpenses = "dev.addTransactions.includeExpenses"
            static let includeTransfers = "dev.addTransactions.includeTransfers"
            static let includeSplits = "dev.addTransactions.includeSplits"
            static let fixtureName = "dev.addTransactions.fixtureName"
        }

        enum Defaults {
            static let count = 1
            static let minValue = "0"
            static let maxValue = "1000"
            static let fixtureName = "demo"
        }

        static let errorTitle = "Error"
    }
}

// MARK: - Private Methods

private extension DevAddTransactionsViewModel {
    /// The random section's input as a request, or the first problem with it.
    func makeRequest() throws -> RandomTransactionsRequest {
        guard let min = Self.decimal(minValue), let max = Self.decimal(maxValue) else {
            throw RandomTransactionsError.invalidValues
        }
        var types = Set<TransactionType>()
        if includeIncomes { types.insert(.income) }
        if includeExpenses { types.insert(.expense) }
        if includeTransfers { types.insert(.transfer) }
        let request = RandomTransactionsRequest(
            count: count,
            minValue: min,
            maxValue: max,
            startDate: startDate,
            endDate: endDate,
            tags: tags.split(separator: ",").map(String.init),
            types: types,
            includeSplits: includeSplits
        )
        try request.validate()
        return request
    }

    func saveValues() {
        userDefaults.set(count, forKey: Constants.Keys.count)
        userDefaults.set(minValue, forKey: Constants.Keys.minValue)
        userDefaults.set(maxValue, forKey: Constants.Keys.maxValue)
        userDefaults.set(startDate, forKey: Constants.Keys.startDate)
        userDefaults.set(endDate, forKey: Constants.Keys.endDate)
        userDefaults.set(tags, forKey: Constants.Keys.tags)
        userDefaults.set(includeIncomes, forKey: Constants.Keys.includeIncomes)
        userDefaults.set(includeExpenses, forKey: Constants.Keys.includeExpenses)
        userDefaults.set(includeTransfers, forKey: Constants.Keys.includeTransfers)
        userDefaults.set(includeSplits, forKey: Constants.Keys.includeSplits)
        userDefaults.set(fixtureName, forKey: Constants.Keys.fixtureName)
    }

    /// Accepts both `.` and `,` as the decimal separator.
    static func decimal(_ text: String) -> Decimal? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }
}
