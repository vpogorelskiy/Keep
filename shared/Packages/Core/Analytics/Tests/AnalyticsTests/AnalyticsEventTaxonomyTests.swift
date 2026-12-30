import XCTest
@testable import Analytics

final class AnalyticsEventTaxonomyTests: XCTestCase {
    // MARK: - Screen views

    func testScreenView() {
        let event = AnalyticsEvent.screenView(.transactionsList)
        XCTAssertEqual(event.name, "screen_view")
        XCTAssertEqual(event.parameters["screen_name"], "transactions_list")
    }

    func testAllScreenNames() {
        let expected: [AnalyticsScreen: String] = [
            .transactionsList: "transactions_list",
            .addTransaction: "add_transaction",
            .editTransaction: "edit_transaction",
            .addGroupTransaction: "add_group_transaction",
            .editGroupTransaction: "edit_group_transaction",
            .voiceInput: "voice_input",
            .accountsList: "accounts_list",
            .addAccount: "add_account",
            .editAccount: "edit_account",
            .accountType: "account_type",
            .categoriesList: "categories_list",
            .addCategory: "add_category",
            .parentCategoryPicker: "parent_category_picker",
            .deleteCategory: "delete_category",
            .categoryMoveDestination: "category_move_destination",
            .overview: "overview",
            .home: "home",
            .favoritesList: "favorites_list",
            .addFavorite: "add_favorite",
            .editFavorite: "edit_favorite",
            .tagsList: "tags_list",
            .tagsPicker: "tags_picker",
            .deleteTag: "delete_tag",
            .settings: "settings",
            .exportTransactions: "export_transactions",
            .importTransactions: "import_transactions",
            .importReview: "import_review",
            .importDuplicates: "import_duplicates",
            .importIssues: "import_issues",
            .importProgress: "import_progress",
            .importResult: "import_result",
            .sharing: "sharing",
            .shareSpace: "share_budget",
            .incomingFile: "incoming_file",
            .donation: "donation",
            .about: "about",
            .openSourceLibraries: "open_source_libraries",
            .licenseText: "license_text"
        ]
        XCTAssertEqual(expected.count, 38)
        for (screen, rawValue) in expected {
            XCTAssertEqual(screen.rawValue, rawValue, "Screen \(screen) has wrong raw value")
        }
    }

    // MARK: - View actions

    func testTransactionAddTapped() {
        let fab = AnalyticsEvent.transactionAddTapped(entryPoint: .fab)
        XCTAssertEqual(fab.name, "transaction_add_tapped")
        XCTAssertEqual(fab.parameters["entry_point"], "fab")

        let dateHeader = AnalyticsEvent.transactionAddTapped(entryPoint: .dateHeader)
        XCTAssertEqual(dateHeader.parameters["entry_point"], "date_header")

        let voice = AnalyticsEvent.transactionAddTapped(entryPoint: .voice)
        XCTAssertEqual(voice.parameters["entry_point"], "voice")
    }

    func testViewActionEventNames() {
        XCTAssertEqual(AnalyticsEvent.transactionEditTapped.name, "transaction_edit_tapped")
        XCTAssertEqual(AnalyticsEvent.transactionCopyTapped.name, "transaction_copy_tapped")
        XCTAssertEqual(AnalyticsEvent.transactionGroupAddTapped.name, "transaction_group_add_tapped")
        XCTAssertEqual(AnalyticsEvent.favoriteAddTapped.name, "favorite_add_tapped")
        XCTAssertEqual(AnalyticsEvent.voiceInputStarted.name, "voice_input_started")
        let finished = AnalyticsEvent.voiceInputFinished(outcome: .sheet, parser: .regexTimeout)
        XCTAssertEqual(finished.name, "voice_input_finished")
        XCTAssertEqual(finished.parameters["outcome"], "sheet")
        XCTAssertEqual(finished.parameters["parser"], "regex_timeout")
        XCTAssertNil(AnalyticsEvent.voiceInputFinished(outcome: .noSpeech).parameters["parser"])
        XCTAssertEqual(AnalyticsVoiceOutcome.siri.rawValue, "siri")
        XCTAssertEqual(AnalyticsVoiceOutcome.siriRetry.rawValue, "siri_retry")
        XCTAssertEqual(AnalyticsVoiceOutcome.siriNotSaved.rawValue, "siri_not_saved")
        XCTAssertEqual(AnalyticsEvent.accountSelected.name, "account_selected")
        XCTAssertEqual(AnalyticsEvent.budgetCreatePlanTapped.name, "budget_create_plan_tapped")
        XCTAssertEqual(AnalyticsEvent.budgetEditPlanTapped.name, "budget_edit_plan_tapped")
    }

    func testCategoryTapped() {
        let withChildren = AnalyticsEvent.categoryTapped(hasChildren: true)
        XCTAssertEqual(withChildren.name, "category_tapped")
        XCTAssertEqual(withChildren.parameters["has_children"], "true")
        XCTAssertEqual(AnalyticsEvent.categoryTapped(hasChildren: false).parameters["has_children"], "false")
    }

    // MARK: - UI interactions

    func testRowTapped() {
        let event = AnalyticsEvent.rowTapped(entityType: .transaction)
        XCTAssertEqual(event.name, "row_tapped")
        XCTAssertEqual(event.parameters["entity_type"], "transaction")
    }

    func testSheetDismissed() {
        let event = AnalyticsEvent.sheetDismissed(screen: .addTransaction)
        XCTAssertEqual(event.name, "sheet_dismissed")
        XCTAssertEqual(event.parameters["screen_name"], "add_transaction")
    }

    func testCloseTapped() {
        let event = AnalyticsEvent.closeTapped(screen: .addAccount)
        XCTAssertEqual(event.name, "close_tapped")
        XCTAssertEqual(event.parameters["screen_name"], "add_account")
    }

    func testDocumentRecoveryActionTapped() {
        let event = AnalyticsEvent.documentRecoveryActionTapped(.useLocalStorage)
        XCTAssertEqual(event.name, "document_recovery_action_tapped")
        XCTAssertEqual(event.parameters["action"], "use_local_storage")
        XCTAssertEqual(AnalyticsScreen.documentRecovery.rawValue, "document_recovery")
        XCTAssertEqual(AnalyticsScreen.analyticsConsent.rawValue, "analytics_consent")
    }

    func testSharedAccessEvents() {
        let created = AnalyticsEvent.sharedSpaceCreated(location: .appFolder)
        XCTAssertEqual(created.name, "shared_budget_created")
        XCTAssertEqual(created.parameters["location"], "app_folder")
        let left = AnalyticsEvent.sharedSpaceLeft(role: .participant)
        XCTAssertEqual(left.name, "shared_budget_left")
        XCTAssertEqual(left.parameters["role"], "participant")
        XCTAssertEqual(AnalyticsEvent.sharedSpaceLeft(role: .unknown).parameters["role"], "unknown")
        let classified = AnalyticsEvent.incomingFileClassified(.viewOnlyShare)
        XCTAssertEqual(classified.name, "incoming_file_classified")
        XCTAssertEqual(classified.parameters["case"], "view_only_share")
        let action = AnalyticsEvent.incomingFileActionTapped(.openCopy, fileCase: .viewOnlyShare)
        XCTAssertEqual(action.name, "incoming_file_action_tapped")
        XCTAssertEqual(action.parameters["action"], "open_copy")
        XCTAssertEqual(action.parameters["case"], "view_only_share")
    }

    func testAppLockChanged() {
        let event = AnalyticsEvent.appLockChanged(enabled: true, delay: "one_minute")
        XCTAssertEqual(event.name, "app_lock_changed")
        XCTAssertEqual(event.parameters["enabled"], "true")
        XCTAssertEqual(event.parameters["delay"], "one_minute")
        XCTAssertEqual(AnalyticsScreen.appLock.rawValue, "app_lock")
        XCTAssertEqual(AnalyticsScreen.appLockDelay.rawValue, "app_lock_delay")
        XCTAssertEqual(AnalyticsScreen.budget.rawValue, "budget")
        XCTAssertEqual(AnalyticsScreen.budgetEditor.rawValue, "budget_editor")
        XCTAssertEqual(AnalyticsScreen.budgetCategoryPicker.rawValue, "budget_category_picker")
    }

    func testRepeatSettingsScreen() {
        XCTAssertEqual(AnalyticsScreen.repeatSettings.rawValue, "repeat_settings")
    }

    func testRecurringRuleScreens() {
        XCTAssertEqual(AnalyticsScreen.recurringRules.rawValue, "recurring_rules")
        XCTAssertEqual(AnalyticsScreen.addRecurringRule.rawValue, "add_recurring_rule")
        XCTAssertEqual(AnalyticsScreen.editRecurringRule.rawValue, "edit_recurring_rule")
    }

    func testAlertActionTapped() {
        let event = AnalyticsEvent.alertActionTapped(alertId: "delete_account", action: .delete)
        XCTAssertEqual(event.name, "alert_action_tapped")
        XCTAssertEqual(event.parameters["alert_id"], "delete_account")
        XCTAssertEqual(event.parameters["action"], "delete")
    }

    // MARK: - CRUD

    func testEntityCreatedWithoutEntryMethod() {
        let event = AnalyticsEvent.entityCreated(.account)
        XCTAssertEqual(event.name, "entity_created")
        XCTAssertEqual(event.parameters["entity_type"], "account")
        XCTAssertNil(event.parameters["entry_method"])
    }

    func testEntityCreatedWithEntryMethod() {
        let event = AnalyticsEvent.entityCreated(.transaction, entryMethod: .voice)
        XCTAssertEqual(event.name, "entity_created")
        XCTAssertEqual(event.parameters["entity_type"], "transaction")
        XCTAssertEqual(event.parameters["entry_method"], "voice")
    }

    func testAllEntryMethods() {
        let expected: [AnalyticsEntryMethod: String] = [
            .manual: "manual",
            .voice: "voice",
            .copy: "copy",
            .favorite: "favorite",
            .groupChild: "group_child"
        ]
        for (method, rawValue) in expected {
            XCTAssertEqual(method.rawValue, rawValue)
        }
    }

    func testEntityUpdatedAndDeleted() {
        XCTAssertEqual(AnalyticsEvent.entityUpdated(.category).name, "entity_updated")
        XCTAssertEqual(AnalyticsEvent.entityUpdated(.category).parameters["entity_type"], "category")
        XCTAssertEqual(AnalyticsEvent.entityDeleted(.favorite).name, "entity_deleted")
        XCTAssertEqual(AnalyticsEvent.entityDeleted(.favorite).parameters["entity_type"], "favorite")
    }

    // MARK: - Storage

    func testDocumentEvents() {
        XCTAssertEqual(AnalyticsEvent.documentCreated(storage: .local).name, "document_created")
        XCTAssertEqual(AnalyticsEvent.documentCreated(storage: .local).parameters["storage"], "local")
        XCTAssertEqual(AnalyticsEvent.documentOpened(storage: .shared).name, "document_opened")
        XCTAssertEqual(AnalyticsEvent.documentOpened(storage: .shared).parameters["storage"], "shared")
        XCTAssertEqual(AnalyticsEvent.documentSaved(storage: .local).name, "document_saved")
    }

    // MARK: - Errors

    func testErrorOccurred() {
        let event = AnalyticsEvent.errorOccurred(
            layer: .localStore,
            errorType: "DatabaseError",
            entityType: .account,
            operation: .migrate
        )
        XCTAssertEqual(event.name, "error_occurred")
        XCTAssertEqual(event.parameters["layer"], "local_store")
        XCTAssertEqual(event.parameters["error_type"], "DatabaseError")
        XCTAssertEqual(event.parameters["entity_type"], "account")
        XCTAssertEqual(event.parameters["operation"], "migrate")
    }

    func testErrorOccurredWithoutOptionals() {
        let event = AnalyticsEvent.errorOccurred(
            layer: .automerge,
            errorType: "SaveFailed",
            entityType: nil,
            operation: nil
        )
        XCTAssertNil(event.parameters["entity_type"])
        XCTAssertNil(event.parameters["operation"])
    }

    // MARK: - Recurring transactions

    func testRecurringEvents() {
        XCTAssertEqual(AnalyticsEvent.recurringRuleScopeChanged(to: .private).name, "recurring_rule_scope_changed")
        XCTAssertEqual(AnalyticsEvent.recurringRuleScopeChanged(to: .private).parameters, ["scope": "private"])
        XCTAssertEqual(AnalyticsEvent.recurringRuleScopeChanged(to: .shared).parameters, ["scope": "shared"])
        XCTAssertEqual(AnalyticsEvent.recurringOccurrenceCreated(as: .draft).name, "recurring_occurrence_created")
        XCTAssertEqual(AnalyticsEvent.recurringOccurrenceCreated(as: .draft).parameters, ["created_as": "draft"])
        XCTAssertEqual(AnalyticsEvent.recurringOccurrenceCreated(as: .transaction).parameters, ["created_as": "transaction"])
        XCTAssertEqual(
            AnalyticsEvent.recurringOccurrenceCreated(as: .draftFallback).parameters,
            ["created_as": "draft_fallback"]
        )
        XCTAssertEqual(AnalyticsEvent.recurringDraftSkipped.name, "recurring_draft_skipped")
        XCTAssertEqual(AnalyticsEvent.recurringDraftSkipped.parameters, [:])
    }

    // MARK: - Donations

    func testDonationEvents() {
        XCTAssertEqual(AnalyticsEvent.donationOpened(source: .supportCard).name, "donation_opened")
        XCTAssertEqual(AnalyticsEvent.donationOpened(source: .supportCard).parameters, ["source": "support_card"])
        XCTAssertEqual(AnalyticsEvent.donationOpened(source: .settings).parameters, ["source": "settings"])
        XCTAssertEqual(AnalyticsEvent.donationOpened(source: .about).parameters, ["source": "about"])
        let finished = AnalyticsEvent.donationFinished(tier: .twentyFive, quantity: 3, result: .pending, source: .about)
        XCTAssertEqual(finished.name, "donation_finished")
        XCTAssertEqual(finished.parameters, ["tier": "25", "quantity": "3", "result": "pending", "source": "about"])
        XCTAssertEqual(
            [AnalyticsDonationTier.one, .ten, .twentyFive].map(\.rawValue),
            ["1", "10", "25"]
        )
        XCTAssertEqual(
            [AnalyticsDonationResult.purchased, .cancelled, .failed].map(\.rawValue),
            ["purchased", "cancelled", "failed"]
        )
        XCTAssertEqual(AnalyticsEvent.supportCardShown.name, "support_card_shown")
        XCTAssertEqual(AnalyticsEvent.supportCardShown.parameters, [:])
        XCTAssertEqual(AnalyticsEvent.supportCardDismissed.name, "support_card_dismissed")
        XCTAssertEqual(AnalyticsEvent.supportCardDismissed.parameters, [:])
    }

    // MARK: - Apple Pay payments

    func testWalletPayment() {
        let saved = AnalyticsEvent.walletPayment(outcome: .saved, converted: true)
        XCTAssertEqual(saved.name, "wallet_payment")
        XCTAssertEqual(saved.parameters, ["outcome": "saved", "converted": "true"])
        XCTAssertEqual(AnalyticsEvent.walletPayment(outcome: .setupCheck).parameters["converted"], "false")
        XCTAssertEqual(
            [
                AnalyticsWalletPaymentOutcome.saved, .setupCheck, .amountUnreadable, .noAccount, .noRate, .notSaved
            ].map(\.rawValue),
            ["saved", "setup_check", "amount_unreadable", "no_account", "no_rate", "not_saved"]
        )
        let tapped = AnalyticsEvent.applePaySetupTapped(step: .turnOnAutomation)
        XCTAssertEqual(tapped.name, "apple_pay_setup_tapped")
        XCTAssertEqual(tapped.parameters, ["step": "turn_on_automation"])
        XCTAssertEqual(
            [AnalyticsApplePaySetupStep.addShortcut, .testShortcut, .turnOnAutomation, .allowNotifications].map(\.rawValue),
            ["add_shortcut", "test_shortcut", "turn_on_automation", "allow_notifications"]
        )
        XCTAssertEqual(AnalyticsScreen.applePay.rawValue, "apple_pay")
        XCTAssertEqual(AnalyticsScreen.applePayMerchants.rawValue, "apple_pay_merchants")
    }

    // MARK: - All entity types

    func testAllEntityTypes() {
        let expected: [AnalyticsEntityType: String] = [
            .transaction: "transaction",
            .account: "account",
            .category: "category",
            .project: "project",
            .favorite: "favorite",
            .tag: "tag",
            .recurringRule: "recurring_rule",
            .budgetLine: "budget_line",
            .merchantCategory: "merchant_category"
        ]
        for (type, rawValue) in expected {
            XCTAssertEqual(type.rawValue, rawValue)
        }
    }
}
