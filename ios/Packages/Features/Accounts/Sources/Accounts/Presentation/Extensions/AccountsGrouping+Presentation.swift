import Assets

/// Menu labels for the grouping options.
extension AccountsGrouping {
    // MARK: - Public Variables

    /// The option's label in the Group-by menu.
    var title: String {
        switch self {
        case .category: Strings.Common.category
        case .type: Strings.Accounts.formTypeLabel
        case .currency: Strings.Accounts.formCurrency
        }
    }
}
