import Foundation

// MARK: - Supporting enums (raw values = the cross-platform string contract)

/// The screens analytics reports a view of.
public enum AnalyticsScreen: String, Sendable {
    case transactionsList = "transactions_list"
    case addTransaction = "add_transaction"
    case editTransaction = "edit_transaction"
    case addGroupTransaction = "add_group_transaction"
    case editGroupTransaction = "edit_group_transaction"
    /// The Repeat sheet over Add, Edit and Copy transaction.
    case repeatSettings = "repeat_settings"
    /// Settings › Manage › Recurring.
    case recurringRules = "recurring_rules"
    /// Settings › Apple Pay.
    case applePay = "apple_pay"
    /// Settings › Apple Pay › Merchants.
    case applePayMerchants = "apple_pay_merchants"
    case addRecurringRule = "add_recurring_rule"
    case editRecurringRule = "edit_recurring_rule"
    case voiceInput = "voice_input"
    case accountsList = "accounts_list"
    case addAccount = "add_account"
    case editAccount = "edit_account"
    case accountType = "account_type"
    case categoriesList = "categories_list"
    case addCategory = "add_category"
    case parentCategoryPicker = "parent_category_picker"
    case deleteCategory = "delete_category"
    case categoryMoveDestination = "category_move_destination"
    case overview = "overview"
    /// The Home tab: favorites, This month and Balance.
    case home = "home"
    case favoritesList = "favorites_list"
    case addFavorite = "add_favorite"
    case editFavorite = "edit_favorite"
    /// Settings › Manage › Tags.
    case tagsList = "tags_list"
    /// The tag picker over Add Transaction, Add Favorite and recurring rules.
    case tagsPicker = "tags_picker"
    /// The sheet that confirms deleting a tag some transactions use.
    case deleteTag = "delete_tag"
    case settings = "settings"
    case exportTransactions = "export_transactions"
    case importTransactions = "import_transactions"
    case importReview = "import_review"
    case importDuplicates = "import_duplicates"
    case importIssues = "import_issues"
    case importProgress = "import_progress"
    case importResult = "import_result"
    case sharing = "sharing"
    /// The Share Space sheet. The wire name predates "space" and stays for history.
    case shareSpace = "share_budget"
    case incomingFile = "incoming_file"
    /// The donation sheet (Support Keep; the UI says "tip", ADR 0045).
    case donation = "donation"
    case documentRecovery = "document_recovery"
    case about = "about"
    case openSourceLibraries = "open_source_libraries"
    case licenseText = "license_text"
    case appLock = "app_lock"
    case appLockDelay = "app_lock_delay"
    case budget = "budget"
    case budgetEditor = "budget_editor"
    case budgetCategoryPicker = "budget_category_picker"
    /// The first-launch question about sharing usage statistics. Collection is still off
    /// while it's shown, so this screen view never reaches Firebase; it stays for the console log.
    case analyticsConsent = "analytics_consent"
}

/// A button on the blocking recovery screen.
public enum AnalyticsDocumentRecoveryAction: String, Sendable {
    case tryAgain = "try_again"
    case useLocalStorage = "use_local_storage"
    case saveToNewFile = "save_to_new_file"
    case openAnotherFile = "open_another_file"
    case shareFile = "share_file"
    case done = "done"
}

/// Where a new shared space's file was created.
public enum AnalyticsSharedSpaceLocation: String, Sendable {
    case appFolder = "app_folder"
    case otherFolder = "other_folder"
}

/// The current user's role in a shared space, as iCloud reports it.
public enum AnalyticsSharedSpaceRole: String, Sendable {
    case owner
    case participant
    /// The file's storage reports no roles, as on Android.
    case unknown
}

/// What an incoming `.keep` file was classified as.
public enum AnalyticsIncomingFileCase: String, Sendable {
    case alreadyActive = "already_active"
    case switchShared = "switch_shared"
    case join
    case useOnThisDevice = "use_on_this_device"
    case useOwnFile = "use_own_file"
    case copy
    case viewOnlyShare = "view_only_share"
    case unreadable
    case newerFormat = "newer_format"
}

/// What the user chose on an incoming-file sheet.
public enum AnalyticsIncomingFileAction: String, Sendable {
    case confirm
    case openCopy = "open_copy"
    case dismiss
}

/// The kinds of entity a create, update or delete event is about.
public enum AnalyticsEntityType: String, Sendable {
    case transaction = "transaction"
    case account = "account"
    case category = "category"
    case project = "project"
    case favorite = "favorite"
    case tag = "tag"
    case recurringRule = "recurring_rule"
    case budgetLine = "budget_line"
    case merchantCategory = "merchant_category"
}

/// How a new transaction was entered.
public enum AnalyticsEntryMethod: String, Sendable {
    case manual = "manual"
    case voice = "voice"
    case copy = "copy"
    case favorite = "favorite"
    case groupChild = "group_child"
}

/// How a voice capture ended.
public enum AnalyticsVoiceOutcome: String, Sendable {
    case sheet = "sheet"
    case cancelled = "cancelled"
    case noSpeech = "no_speech"
    case unavailable = "unavailable"
    /// A Siri entry was saved as a draft by the Siri run that queued it.
    case siri = "siri"
    /// A queued Siri entry was saved on a later launch or return to the app.
    case siriRetry = "siri_retry"
    /// A Siri entry was dropped (no account, saving kept failing); the user was notified.
    case siriNotSaved = "siri_not_saved"
}

/// What turned a transcript into transaction fields.
public enum AnalyticsVoiceParser: String, Sendable {
    case llm = "llm"
    case regex = "regex"
    case regexTimeout = "regex_timeout"
}

/// Where the Add Transaction sheet was opened from.
public enum AnalyticsEntryPoint: String, Sendable {
    case fab = "fab"
    case voice = "voice"
    case dateHeader = "date_header"
}

/// Where a recurring rule is kept: this device or the space (`RecurringRule.Scope`).
public enum AnalyticsRecurringRuleScope: String, Sendable {
    case `private` = "private"
    case shared = "shared"
}

/// What a due occurrence of a recurring rule was created as.
public enum AnalyticsRecurringOccurrenceKind: String, Sendable {
    case draft = "draft"
    /// A normal transaction (the rule adds automatically).
    case transaction = "transaction"
    /// A draft because the automatic transaction wasn't valid (its account or category is gone).
    case draftFallback = "draft_fallback"
}

/// Where the document is kept: on this device or in a shared file.
public enum AnalyticsStorageKind: String, Sendable {
    case local = "local"
    case shared = "shared"
}

/// The layer of the app an error came from.
public enum AnalyticsErrorLayer: String, Sendable {
    case data = "data"
    case automerge = "automerge"
    /// The SQLite query store (SQLiteStore).
    case localStore = "local_store"
    case domain = "domain"
    case presentation = "presentation"
}

/// What the app was doing when an error happened.
public enum AnalyticsOperation: String, Sendable {
    case create = "create"
    case open = "open"
    case save = "save"
    case read = "read"
    case write = "write"
    case delete = "delete"
    case migrate = "migrate"
}

/// The button a user pressed on an alert.
public enum AnalyticsAlertAction: String, Sendable {
    case confirm = "confirm"
    case cancel = "cancel"
    case delete = "delete"
}

/// Where the donation sheet was opened from.
public enum AnalyticsDonationSource: String, Sendable {
    case settings = "settings"
    case about = "about"
    case supportCard = "support_card"
}

/// The donation product, by its euro price tier.
public enum AnalyticsDonationTier: String, Sendable {
    case one = "1"
    case ten = "10"
    case twentyFive = "25"
}

/// How a donation purchase ended.
public enum AnalyticsDonationResult: String, Sendable {
    case purchased
    case cancelled
    case pending
    case failed
}

/// A setup step's button on Settings › Apple Pay.
public enum AnalyticsApplePaySetupStep: String, Sendable {
    case addShortcut = "add_shortcut"
    case testShortcut = "test_shortcut"
    case turnOnAutomation = "turn_on_automation"
    case allowNotifications = "allow_notifications"
}

/// What became of one run of the Apple Pay intent. A draft with several problems reports
/// the first of `amountUnreadable`, `noAccount`, `noRate`.
public enum AnalyticsWalletPaymentOutcome: String, Sendable {
    /// A complete draft was saved.
    case saved
    /// The manual run of the shortcut (all values empty): nothing saved.
    case setupCheck = "setup_check"
    /// Saved without an amount: the amount text couldn't be read.
    case amountUnreadable = "amount_unreadable"
    /// Saved without an account (none exists, or the accounts couldn't be read).
    case noAccount = "no_account"
    /// Saved without an amount: no exchange rate into the account's currency.
    case noRate = "no_rate"
    /// The draft couldn't be stored; the user was told through Shortcuts.
    case notSaved = "not_saved"
}

// MARK: - Taxonomy factories

extension AnalyticsEvent {
    // MARK: - Screen views

    public static func screenView(_ screen: AnalyticsScreen) -> AnalyticsEvent {
        AnalyticsEvent(name: "screen_view", parameters: ["screen_name": screen.rawValue])
    }

    // MARK: - View actions

    public static func transactionAddTapped(entryPoint: AnalyticsEntryPoint) -> AnalyticsEvent {
        AnalyticsEvent(name: "transaction_add_tapped", parameters: ["entry_point": entryPoint.rawValue])
    }

    public static var transactionEditTapped: AnalyticsEvent {
        AnalyticsEvent(name: "transaction_edit_tapped")
    }

    public static var transactionCopyTapped: AnalyticsEvent {
        AnalyticsEvent(name: "transaction_copy_tapped")
    }

    public static var transactionGroupAddTapped: AnalyticsEvent {
        AnalyticsEvent(name: "transaction_group_add_tapped")
    }

    public static var favoriteAddTapped: AnalyticsEvent {
        AnalyticsEvent(name: "favorite_add_tapped")
    }

    public static var voiceInputStarted: AnalyticsEvent {
        AnalyticsEvent(name: "voice_input_started")
    }

    public static func voiceInputFinished(
        outcome: AnalyticsVoiceOutcome,
        parser: AnalyticsVoiceParser? = nil
    ) -> AnalyticsEvent {
        var params = ["outcome": outcome.rawValue]
        if let parser { params["parser"] = parser.rawValue }
        return AnalyticsEvent(name: "voice_input_finished", parameters: params)
    }

    public static func categoryTapped(hasChildren: Bool) -> AnalyticsEvent {
        AnalyticsEvent(name: "category_tapped", parameters: ["has_children": hasChildren ? "true" : "false"])
    }

    /// Budget tab: Create Plan.
    public static var budgetCreatePlanTapped: AnalyticsEvent {
        AnalyticsEvent(name: "budget_create_plan_tapped")
    }

    /// Budget tab: the pencil that opens the plan editor.
    public static var budgetEditPlanTapped: AnalyticsEvent {
        AnalyticsEvent(name: "budget_edit_plan_tapped")
    }

    public static var accountSelected: AnalyticsEvent {
        AnalyticsEvent(name: "account_selected")
    }

    // MARK: - UI interactions

    public static func rowTapped(entityType: AnalyticsEntityType) -> AnalyticsEvent {
        AnalyticsEvent(name: "row_tapped", parameters: ["entity_type": entityType.rawValue])
    }

    public static func sheetDismissed(screen: AnalyticsScreen) -> AnalyticsEvent {
        AnalyticsEvent(name: "sheet_dismissed", parameters: ["screen_name": screen.rawValue])
    }

    public static func closeTapped(screen: AnalyticsScreen) -> AnalyticsEvent {
        AnalyticsEvent(name: "close_tapped", parameters: ["screen_name": screen.rawValue])
    }

    public static func alertActionTapped(alertId: String, action: AnalyticsAlertAction) -> AnalyticsEvent {
        AnalyticsEvent(name: "alert_action_tapped", parameters: [
            "alert_id": alertId,
            "action": action.rawValue
        ])
    }

    /// App lock was turned on or off, or its delay changed. `delay`: `immediately`, `one_minute`,
    /// `five_minutes` (`AppLockDelay` raw values).
    public static func appLockChanged(enabled: Bool, delay: String) -> AnalyticsEvent {
        AnalyticsEvent(name: "app_lock_changed", parameters: [
            "enabled": enabled ? "true" : "false",
            "delay": delay
        ])
    }

    public static func documentRecoveryActionTapped(_ action: AnalyticsDocumentRecoveryAction) -> AnalyticsEvent {
        AnalyticsEvent(name: "document_recovery_action_tapped", parameters: ["action": action.rawValue])
    }

    // MARK: - Shared access

    // The shared space was called a budget when these events were named; the wire names stay for history.

    public static func sharedSpaceCreated(location: AnalyticsSharedSpaceLocation) -> AnalyticsEvent {
        AnalyticsEvent(name: "shared_budget_created", parameters: ["location": location.rawValue])
    }

    public static func sharedSpaceLeft(role: AnalyticsSharedSpaceRole) -> AnalyticsEvent {
        AnalyticsEvent(name: "shared_budget_left", parameters: ["role": role.rawValue])
    }

    public static func incomingFileClassified(_ fileCase: AnalyticsIncomingFileCase) -> AnalyticsEvent {
        AnalyticsEvent(name: "incoming_file_classified", parameters: ["case": fileCase.rawValue])
    }

    public static func incomingFileActionTapped(
        _ action: AnalyticsIncomingFileAction,
        fileCase: AnalyticsIncomingFileCase
    ) -> AnalyticsEvent {
        AnalyticsEvent(name: "incoming_file_action_tapped", parameters: ["action": action.rawValue, "case": fileCase.rawValue])
    }

    // MARK: - CRUD

    public static func entityCreated(_ type: AnalyticsEntityType, entryMethod: AnalyticsEntryMethod? = nil) -> AnalyticsEvent {
        var params: [String: String] = ["entity_type": type.rawValue]
        if let entryMethod { params["entry_method"] = entryMethod.rawValue }
        return AnalyticsEvent(name: "entity_created", parameters: params)
    }

    public static func entityUpdated(_ type: AnalyticsEntityType) -> AnalyticsEvent {
        AnalyticsEvent(name: "entity_updated", parameters: ["entity_type": type.rawValue])
    }

    public static func entityDeleted(_ type: AnalyticsEntityType) -> AnalyticsEvent {
        AnalyticsEvent(name: "entity_deleted", parameters: ["entity_type": type.rawValue])
    }

    // MARK: - Recurring transactions

    /// A recurring rule moved between this device and the shared space file.
    public static func recurringRuleScopeChanged(to scope: AnalyticsRecurringRuleScope) -> AnalyticsEvent {
        AnalyticsEvent(name: "recurring_rule_scope_changed", parameters: ["scope": scope.rawValue])
    }

    /// The app created a due occurrence of a recurring rule.
    public static func recurringOccurrenceCreated(as kind: AnalyticsRecurringOccurrenceKind) -> AnalyticsEvent {
        AnalyticsEvent(name: "recurring_occurrence_created", parameters: ["created_as": kind.rawValue])
    }

    /// A draft of a recurring rule was deleted, so its day is skipped.
    public static var recurringDraftSkipped: AnalyticsEvent {
        AnalyticsEvent(name: "recurring_draft_skipped")
    }

    // MARK: - Storage

    public static func documentCreated(storage: AnalyticsStorageKind) -> AnalyticsEvent {
        AnalyticsEvent(name: "document_created", parameters: ["storage": storage.rawValue])
    }

    public static func documentOpened(storage: AnalyticsStorageKind) -> AnalyticsEvent {
        AnalyticsEvent(name: "document_opened", parameters: ["storage": storage.rawValue])
    }

    public static func documentSaved(storage: AnalyticsStorageKind) -> AnalyticsEvent {
        AnalyticsEvent(name: "document_saved", parameters: ["storage": storage.rawValue])
    }

    // MARK: - Errors

    public static func errorOccurred(
        layer: AnalyticsErrorLayer,
        errorType: String,
        entityType: AnalyticsEntityType?,
        operation: AnalyticsOperation?
    ) -> AnalyticsEvent {
        var params: [String: String] = [
            "layer": layer.rawValue,
            "error_type": errorType
        ]
        if let entityType { params["entity_type"] = entityType.rawValue }
        if let operation { params["operation"] = operation.rawValue }
        return AnalyticsEvent(name: "error_occurred", parameters: params)
    }

    // MARK: - Donations (ADR 0045)

    /// The donation sheet opened.
    public static func donationOpened(source: AnalyticsDonationSource) -> AnalyticsEvent {
        AnalyticsEvent(name: "donation_opened", parameters: ["source": source.rawValue])
    }

    /// A donation purchase ended. `quantity` is how many of `tier` one purchase bought (1...10).
    public static func donationFinished(
        tier: AnalyticsDonationTier,
        quantity: Int,
        result: AnalyticsDonationResult,
        source: AnalyticsDonationSource
    ) -> AnalyticsEvent {
        AnalyticsEvent(name: "donation_finished", parameters: [
            "tier": tier.rawValue,
            "quantity": String(quantity),
            "result": result.rawValue,
            "source": source.rawValue
        ])
    }

    /// The one-time support card appeared at the top of Overview.
    public static var supportCardShown: AnalyticsEvent {
        AnalyticsEvent(name: "support_card_shown")
    }

    /// The support card's × was tapped (it never shows again).
    public static var supportCardDismissed: AnalyticsEvent {
        AnalyticsEvent(name: "support_card_dismissed")
    }

    // MARK: - Apple Pay payments

    /// A setup step's button was tapped on Settings › Apple Pay.
    public static func applePaySetupTapped(step: AnalyticsApplePaySetupStep) -> AnalyticsEvent {
        AnalyticsEvent(name: "apple_pay_setup_tapped", parameters: ["step": step.rawValue])
    }

    /// One run of the Apple Pay intent. `converted`: the amount was converted into the account's
    /// currency. No amounts, merchants or card names are sent.
    public static func walletPayment(
        outcome: AnalyticsWalletPaymentOutcome,
        converted: Bool = false
    ) -> AnalyticsEvent {
        AnalyticsEvent(name: "wallet_payment", parameters: [
            "outcome": outcome.rawValue,
            "converted": converted ? "true" : "false"
        ])
    }
}
