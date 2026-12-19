import CoreDomain
import Foundation

/// A named dataset stored as `<name>.fixture.json` in this package's resources. Loaded by `FixtureLoader`
/// from the `--ui-fixture` launch argument (screenshot UI tests) or from the developer
/// "Add Transactions" screen.
///
/// Dates are written relative to the day the fixture is loaded (`daysAgo`, optional `monthsAgo` and
/// `time`), so "Today" sections and current-month charts always have data. IDs are fixed, so loading the
/// same fixture twice adds nothing the second time.
struct DataFixture: Decodable, Equatable {
    var categories: [FixtureCategory] = []
    var accounts: [FixtureAccount] = []
    var transactions: [FixtureTransaction] = []
    var favorites: [FixtureFavorite] = []
    var recurringRules: [FixtureRecurringRule] = []
    /// Siri drafts. Recurring drafts aren't listed: the loader runs the occurrence generator, which
    /// makes them from `recurringRules` (`generateFromDaysAgo`).
    var drafts: [FixtureDraft] = []
    /// The budget plan (ADR 0042): written as is, ids are the lines' fixed ids.
    var budgetLines: [FixtureBudgetLine] = []
    /// Apple Pay merchant → category mappings (ADR 0053), under the merchants' own ids.
    var merchantCategories: [FixtureMerchantCategory] = []

    private enum CodingKeys: String, CodingKey {
        case categories, accounts, transactions, favorites, recurringRules, drafts, budgetLines, merchantCategories
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        categories = try container.decodeIfPresent([FixtureCategory].self, forKey: .categories) ?? []
        accounts = try container.decodeIfPresent([FixtureAccount].self, forKey: .accounts) ?? []
        transactions = try container.decodeIfPresent([FixtureTransaction].self, forKey: .transactions) ?? []
        favorites = try container.decodeIfPresent([FixtureFavorite].self, forKey: .favorites) ?? []
        recurringRules = try container.decodeIfPresent([FixtureRecurringRule].self, forKey: .recurringRules) ?? []
        drafts = try container.decodeIfPresent([FixtureDraft].self, forKey: .drafts) ?? []
        budgetLines = try container.decodeIfPresent([FixtureBudgetLine].self, forKey: .budgetLines) ?? []
        merchantCategories = try container.decodeIfPresent(
            [FixtureMerchantCategory].self,
            forKey: .merchantCategories
        ) ?? []
    }
}

struct FixtureMerchantCategory: Decodable, Equatable {
    /// As Wallet sends it.
    let merchant: String
    /// May name a category that doesn't exist, for a mapping whose category was deleted.
    let categoryId: String

    var mapping: MerchantCategory? {
        MerchantCategory(merchant: merchant, categoryId: categoryId)
    }
}

struct FixtureBudgetLine: Decodable, Equatable {
    let kind: BudgetLine.Kind
    /// `.category` lines only.
    var categoryId: String?
    /// Decimal string, e.g. `"600"`.
    let amount: String
    let currencyCode: String

    var line: BudgetLine? {
        guard let value = Amount(string: amount) else { return nil }
        switch kind {
        case .income: return .income(amount: value, currencyCode: currencyCode)
        case .other: return .other(amount: value, currencyCode: currencyCode)
        case .category: return categoryId.map { .category($0, amount: value, currencyCode: currencyCode) }
        }
    }
}

struct FixtureCategory: Decodable, Equatable {
    let id: String
    let name: String
    let type: CategoryType
    var parentCategoryId: String?
    var icon: String?
}

struct FixtureAccount: Decodable, Equatable {
    let id: String
    let name: String
    let type: AccountType
    let currencyCode: String
    /// Decimal string, e.g. `"1250.00"`.
    var initialBalance: String?
    var icon: String?
    var color: String?
}

struct FixtureTransaction: Decodable, Equatable {
    let id: String
    let type: TransactionType
    /// Decimal string, e.g. `"12.50"`. For a transfer: the amount leaving `accountId`.
    ///
    /// Not needed for a split: its amount is the sum of `parts`.
    var amount: String?
    /// Transfer only: the amount arriving to `toAccountId` when currencies differ. Defaults to `amount`.
    var toAmount: String?
    /// Expense/transfer: the account money leaves. Income: the account money arrives to.
    let accountId: String
    /// Transfer only.
    var toAccountId: String?
    var categoryId: String?
    var description: String?
    var tags: [String]?
    /// Whole days before the load day (0 = today).
    let daysAgo: Int
    /// Calendar months before the load day, applied before `daysAgo`.
    ///
    /// `1` with `daysAgo` 0 is the same day last month (clamped to its length), so the date always falls in
    /// the previous month.
    var monthsAgo: Int?
    /// `"HH:mm"`, default `"12:00"`. A time later than now on the load day is clamped to now.
    var time: String?
    /// Makes this a split: income or expense, at least 2 parts. Like the split form, each part is a
    /// transaction with this item's `id` as its `groupId` and this item's type, account, date, tags and
    /// description; there is no record for the split itself (ADR 0067). `amount`, when given, must be
    /// the sum of the parts.
    var parts: [FixtureSplitPart]?
}

struct FixtureSplitPart: Decodable, Equatable {
    let id: String
    /// Decimal string, e.g. `"12.50"`.
    let amount: String
    var categoryId: String?
}

struct FixtureFavorite: Decodable, Equatable {
    let id: String
    let type: TransactionType
    var amount: String?
    let accountId: String
    var toAccountId: String?
    var categoryId: String?
    var description: String?
    var tags: [String]?
    var order: Int?
}

/// A recurring rule. Days count back from the load day like `daysAgo`; negative values are
/// in the future.
struct FixtureRecurringRule: Decodable, Equatable {
    let id: String
    /// In the synced document (everyone in the space) instead of this device only. Default false.
    ///
    /// Must equal `addAutomatically` (automatic rules are shared, draft rules private), or the fixture
    /// is rejected.
    var shared: Bool?
    let type: RecurringRuleType
    /// Decimal string; left out for Any amount. Needs an account (its currency).
    var amount: String?
    /// Left out for Any account (draft rules only).
    var accountId: String?
    let categoryId: String
    var description: String?
    var tags: [String]?
    let frequency: RecurrenceFrequency
    /// Every N units of `frequency`. Default 1.
    var interval: Int?
    let startDaysAgo: Int
    /// The last day an occurrence may fall on; a day in the past lists the rule under Ended.
    var endDaysAgo: Int?
    /// Occurrences due from this day to the load day are generated when the fixture loads (drafts, or
    /// transactions for `addAutomatically`). Left out: nothing is generated before tomorrow.
    var generateFromDaysAgo: Int?
    var addAutomatically: Bool?
    var createdBy: String?
    /// `"HH:mm"`, default `"12:00"`: the rule's creation time on the load day, which its occurrences take.
    var time: String?
}

/// A Siri draft waiting in the Drafts section of Transactions.
struct FixtureDraft: Decodable, Equatable {
    let id: String
    let type: TransactionType
    /// Decimal string. Default 0 (nothing heard yet).
    var amount: String?
    /// Left out while nothing was interpreted.
    var accountId: String?
    var categoryId: String?
    var description: String?
    /// What was said; the row's subtitle.
    let spokenText: String
    /// Still waiting for interpretation: the row reads "Interpreting…". Default false.
    var isInterpreting: Bool?
    /// An Apple Pay payment's merchant and card as Wallet sent them; `nil` for Siri drafts.
    var walletMerchant: String?
    var walletCard: String?
    let daysAgo: Int
    var time: String?
}

/// A fixture turned into domain entities, with its dates resolved against a given "now".
///
/// An entity placed relative to the day the fixture is loaded.
protocol FixtureDated {
    var id: String { get }
    var daysAgo: Int { get }
    var monthsAgo: Int? { get }
    var time: String? { get }
}

extension FixtureTransaction: FixtureDated {}

extension FixtureDraft: FixtureDated {
    /// Drafts are recent: only `daysAgo`.
    var monthsAgo: Int? { nil }
}

struct ResolvedFixture {
    var categories: [SpendingCategory]
    var accounts: [Account]
    var transactions: [Transaction]
    var favorites: [Favorite]
    var recurringRules: [RecurringRule]
    var drafts: [TransactionDraft]
    /// Every tag used by transactions and favorites, lowercased like the tag store keeps them.
    var tags: [String]
}

enum FixtureError: LocalizedError, Equatable {
    case fixtureNotFound(String)
    case invalidAmount(entityId: String, value: String)
    case invalidTime(entityId: String, value: String)
    case unknownAccount(entityId: String, accountId: String)
    case missingAmount(entityId: String)
    case invalidSplit(entityId: String, reason: String)
    case invalidRecurringRule(entityId: String, reason: String)
    case invalidDateOffset(entityId: String)

    var errorDescription: String? {
        switch self {
        case .fixtureNotFound(let name):
            return "Fixture '\(name)' not found. Available: \(FixtureLoader.availableFixtureNames().joined(separator: ", "))"
        case .invalidAmount(let entityId, let value):
            return "Invalid amount '\(value)' in '\(entityId)'"
        case .invalidTime(let entityId, let value):
            return "Invalid time '\(value)' in '\(entityId)' (expected HH:mm)"
        case .unknownAccount(let entityId, let accountId):
            return "'\(entityId)' refers to unknown account '\(accountId)'"
        case .missingAmount(let entityId):
            return "'\(entityId)' has no amount"
        case .invalidSplit(let entityId, let reason):
            return "Split '\(entityId)': \(reason)"
        case let .invalidRecurringRule(entityId, reason):
            return "Recurring rule '\(entityId)': \(reason)"
        case .invalidDateOffset(let entityId):
            return "'\(entityId)': daysAgo and monthsAgo must be zero or more"
        }
    }
}

// MARK: - Resolving

extension DataFixture {
    /// Builds domain entities. `existingAccountIds` are accounts already in the store, which
    /// transactions and favorites may refer to besides the fixture's own accounts.
    func resolve(now: Date, calendar: Calendar, existingAccountIds: Set<String> = []) throws -> ResolvedFixture {
        let knownAccountIds = existingAccountIds.union(accounts.map(\.id))

        let categories = categories
            // Parents before children, so a child never points at a category that isn't stored yet.
            .sorted { $0.parentCategoryId == nil && $1.parentCategoryId != nil }
            .map {
                SpendingCategory(
                    id: $0.id,
                    name: $0.name,
                    parentCategoryId: $0.parentCategoryId,
                    icon: $0.icon,
                    type: $0.type
                )
            }

        let accountCount = accounts.count
        let accounts = try accounts.enumerated().map { index, account in
            // Distinct creation times in file order (first = oldest), so lists sorted by creation
            // date come out the same on every load.
            let createdAt = now.addingTimeInterval(-Double(accountCount - index))
            return Account(
                id: account.id,
                name: account.name,
                type: account.type,
                currencyCode: account.currencyCode,
                initialBalance: try account.initialBalance.map { try Self.amount($0, entityId: account.id) } ?? .zero,
                icon: account.icon,
                color: account.color,
                createdAt: createdAt,
                updatedAt: createdAt
            )
        }

        let transactions = try transactions.flatMap { item -> [Transaction] in
            for accountId in [item.accountId, item.toAccountId].compactMap({ $0 }) where !knownAccountIds.contains(accountId) {
                throw FixtureError.unknownAccount(entityId: item.id, accountId: accountId)
            }
            let date = try Self.date(of: item, now: now, calendar: calendar)
            let tags = Self.normalizedTags(item.tags ?? [])
            if let parts = item.parts {
                return try Self.split(item, parts: parts, date: date, tags: tags)
            }
            guard let amountText = item.amount else { throw FixtureError.missingAmount(entityId: item.id) }
            let amount = try Self.amount(amountText, entityId: item.id)
            var transaction = Transaction(
                id: item.id,
                type: item.type,
                fromAmount: .zero,
                fromAccountId: "",
                categoryId: item.type == .transfer ? nil : item.categoryId,
                description: item.description,
                date: date,
                tags: tags,
                createdAt: date,
                updatedAt: date
            )
            switch item.type {
            case .expense:
                transaction.fromAmount = amount
                transaction.fromAccountId = item.accountId
            case .income:
                transaction.toAmount = amount
                transaction.toAccountId = item.accountId
            case .transfer:
                transaction.fromAmount = amount
                transaction.toAmount = try item.toAmount.map { try Self.amount($0, entityId: item.id) } ?? amount
                transaction.fromAccountId = item.accountId
                transaction.toAccountId = item.toAccountId ?? ""
            }
            return [transaction]
        }

        let favorites = try favorites.enumerated().map { index, item in
            if !knownAccountIds.contains(item.accountId) {
                throw FixtureError.unknownAccount(entityId: item.id, accountId: item.accountId)
            }
            return Favorite(
                id: item.id,
                type: item.type,
                amount: try item.amount.map { try Self.amount($0, entityId: item.id) },
                accountId: item.accountId,
                toAccountId: item.toAccountId,
                categoryId: item.categoryId,
                description: item.description,
                tags: Self.normalizedTags(item.tags ?? []),
                order: item.order ?? index,
                createdAt: now,
                updatedAt: now
            )
        }

        let recurringRules = try recurringRules.map { item in
            try Self.recurringRule(item, knownAccountIds: knownAccountIds, now: now, calendar: calendar)
        }
        let drafts = try drafts.map { item in
            try Self.draft(item, knownAccountIds: knownAccountIds, now: now, calendar: calendar)
        }

        let tags = Self.normalizedTags(
            transactions.flatMap(\.tags) + favorites.flatMap(\.tags) + recurringRules.flatMap(\.tags)
        )
        return ResolvedFixture(
            categories: categories,
            accounts: accounts,
            transactions: transactions,
            favorites: favorites,
            recurringRules: recurringRules,
            drafts: drafts,
            tags: tags
        )
    }

    private static func recurringRule(
        _ item: FixtureRecurringRule,
        knownAccountIds: Set<String>,
        now: Date,
        calendar: Calendar
    ) throws -> RecurringRule {
        if let accountId = item.accountId, !knownAccountIds.contains(accountId) {
            throw FixtureError.unknownAccount(entityId: item.id, accountId: accountId)
        }
        let today = CalendarDay(now, in: calendar)
        let startDate = today.adding(days: -item.startDaysAgo)
        let (hour, minute) = try timeComponents(item.time ?? Constants.defaultTime, entityId: item.id)
        let createdAt = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: calendar.startOfDay(for: now)) ?? now
        let rule = RecurringRule(
            id: item.id,
            scope: item.shared == true ? .shared : .private,
            type: item.type,
            amount: try item.amount.map { try Self.amount($0, entityId: item.id) },
            accountId: item.accountId,
            categoryId: item.categoryId,
            description: item.description ?? "",
            tags: normalizedTags(item.tags ?? []),
            createdBy: item.createdBy,
            frequency: item.frequency,
            interval: item.interval ?? 1,
            startDate: startDate,
            endDate: item.endDaysAgo.map { today.adding(days: -$0) },
            generateFrom: max(startDate, item.generateFromDaysAgo.map { today.adding(days: -$0) } ?? today.adding(days: 1)),
            addAutomatically: item.addAutomatically ?? false,
            createdAt: createdAt,
            updatedAt: createdAt
        )
        do {
            try rule.validate()
        } catch {
            throw FixtureError.invalidRecurringRule(entityId: item.id, reason: "\(error)")
        }
        return rule
    }

    private static func draft(
        _ item: FixtureDraft,
        knownAccountIds: Set<String>,
        now: Date,
        calendar: Calendar
    ) throws -> TransactionDraft {
        if let accountId = item.accountId, !knownAccountIds.contains(accountId) {
            throw FixtureError.unknownAccount(entityId: item.id, accountId: accountId)
        }
        let date = try Self.date(of: item, now: now, calendar: calendar)
        let amount = try item.amount.map { try Self.amount($0, entityId: item.id) } ?? .zero
        let isIncome = item.type == .income
        let transaction = Transaction(
            id: item.id,
            type: item.type,
            fromAmount: isIncome ? .zero : amount,
            toAmount: isIncome ? amount : .zero,
            fromAccountId: isIncome ? "" : item.accountId ?? "",
            toAccountId: isIncome ? item.accountId ?? "" : "",
            categoryId: item.categoryId,
            description: item.description,
            date: date,
            createdAt: date,
            updatedAt: date
        )
        return TransactionDraft(
            transaction: transaction,
            spokenText: item.spokenText,
            // Not a request the Siri processor can read: if a retry pass picks it up, it keeps the
            // draft as a plain one instead of interpreting it.
            pendingInterpretation: item.isInterpreting == true ? Data(Constants.pendingInterpretationMarker.utf8) : nil,
            walletMerchant: item.walletMerchant,
            walletCard: item.walletCard,
            createdAt: date
        )
    }

    /// The parts of a split, in the shape the split form saves (ADR 0067).
    private static func split(
        _ item: FixtureTransaction,
        parts: [FixtureSplitPart],
        date: Date,
        tags: [String]
    ) throws -> [Transaction] {
        guard item.type != .transfer else {
            throw FixtureError.invalidSplit(entityId: item.id, reason: "only incomes and expenses can be split")
        }
        guard parts.count >= Constants.minSplitParts else {
            throw FixtureError.invalidSplit(entityId: item.id, reason: "needs at least \(Constants.minSplitParts) parts")
        }
        let isIncome = item.type == .income
        let children = try parts.map { part in
            let partAmount = try Self.amount(part.amount, entityId: part.id)
            return Transaction(
                id: part.id,
                type: item.type,
                fromAmount: isIncome ? .zero : partAmount,
                toAmount: isIncome ? partAmount : .zero,
                fromAccountId: isIncome ? "" : item.accountId,
                toAccountId: isIncome ? item.accountId : "",
                categoryId: part.categoryId,
                description: item.description,
                date: date,
                tags: tags,
                groupId: item.id,
                createdAt: date,
                updatedAt: date
            )
        }
        let total = children.reduce(Amount.zero) { $0 + (isIncome ? $1.toAmount : $1.fromAmount) }
        if let amountText = item.amount, try Self.amount(amountText, entityId: item.id) != total {
            throw FixtureError.invalidSplit(entityId: item.id, reason: "amount \(amountText) isn't the sum of its parts")
        }
        return children
    }

    /// Normalized like every tag the app writes (`TagName`), without empties or duplicates, in
    /// first-seen order.
    static func normalizedTags(_ tags: [String]) -> [String] {
        TagName.normalized(tags)
    }

    private static func amount(_ string: String, entityId: String) throws -> Amount {
        guard let amount = Amount(string: string) else {
            throw FixtureError.invalidAmount(entityId: entityId, value: string)
        }
        return amount
    }

    private static func date(of item: some FixtureDated, now: Date, calendar: Calendar) throws -> Date {
        let (hour, minute) = try timeComponents(item.time ?? Constants.defaultTime, entityId: item.id)
        let monthsAgo = item.monthsAgo ?? 0
        guard item.daysAgo >= 0, monthsAgo >= 0,
              let month = calendar.date(byAdding: .month, value: -monthsAgo, to: calendar.startOfDay(for: now)),
              let day = calendar.date(byAdding: .day, value: -item.daysAgo, to: month) else {
            throw FixtureError.invalidDateOffset(entityId: item.id)
        }
        let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        return min(date, now)
    }

    private static func timeComponents(_ time: String, entityId: String) throws -> (Int, Int) {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else {
            throw FixtureError.invalidTime(entityId: entityId, value: time)
        }
        return (parts[0], parts[1])
    }

    private enum Constants {
        static let defaultTime = "12:00"
        static let minSplitParts = 2
        static let pendingInterpretationMarker = "fixture"
    }
}
