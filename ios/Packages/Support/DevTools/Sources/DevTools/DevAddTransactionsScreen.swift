import CoreUI
import SwiftUI

/// Developer-only screen (Settings → Developer → Add Transactions). Plain system UI on purpose:
/// it is a debugging tool, not part of the designed app.
struct DevAddTransactionsScreen: View {
    // MARK: - Constructors

    init(viewModel: DevAddTransactionsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - Public Variables

    var body: some View {
        Form {
            Section(Constants.Labels.randomSection) {
                Stepper(value: $viewModel.count, in: 1...Constants.maxCount) {
                    HStack {
                        Text(verbatim: Constants.Labels.count)
                        Spacer()
                        TextField(Constants.Labels.countPlaceholder, value: $viewModel.count, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: Constants.numberFieldWidth)
                            .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.countField)
                    }
                }
                LabeledContent(Constants.Labels.minValue) {
                    TextField(Constants.Labels.minPlaceholder, text: $viewModel.minValue)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.minValueField)
                }
                LabeledContent(Constants.Labels.maxValue) {
                    TextField(Constants.Labels.maxPlaceholder, text: $viewModel.maxValue)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.maxValueField)
                }
                DatePicker(Constants.Labels.startDate, selection: $viewModel.startDate, displayedComponents: .date)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.startDatePicker)
                DatePicker(Constants.Labels.endDate, selection: $viewModel.endDate, displayedComponents: .date)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.endDatePicker)
                TextField(Constants.Labels.tags, text: $viewModel.tags)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.tagsField)
                Toggle(Constants.Labels.incomes, isOn: $viewModel.includeIncomes)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.incomesToggle)
                Toggle(Constants.Labels.expenses, isOn: $viewModel.includeExpenses)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.expensesToggle)
                Toggle(Constants.Labels.transfers, isOn: $viewModel.includeTransfers)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.transfersToggle)
                Toggle(Constants.Labels.splits, isOn: $viewModel.includeSplits)
                    .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.splitsToggle)
                Button(Constants.Labels.create) {
                    Task { await viewModel.create() }
                }
                .disabled(!viewModel.canCreate)
                .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.createButton)
            }

            Section {
                LabeledContent(Constants.Labels.fixtureName) {
                    TextField(Constants.Labels.fixturePlaceholder, text: $viewModel.fixtureName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.fixtureNameField)
                }
                Button(Constants.Labels.loadFixture) {
                    Task { await viewModel.loadFixture() }
                }
                .disabled(!viewModel.canLoadFixture)
                .accessibilityIdentifier(UITestIdentifiers.DevAddTransactions.loadFixtureButton)
            } header: {
                Text(verbatim: Constants.Labels.fixtureSection)
            } footer: {
                Text(verbatim: Constants.Labels.available + viewModel.availableFixtures.joined(separator: ", "))
            }
        }
        .disabled(viewModel.isWorking)
        .overlay {
            if viewModel.isWorking {
                ProgressView()
            }
        }
        .navigationTitle(Constants.Labels.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert(item: $viewModel.alert) { alert in
            Alert(title: Text(verbatim: alert.title), message: alert.message.map { Text(verbatim: $0) })
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: DevAddTransactionsViewModel

    /// Labels are plain `String`s, so SwiftUI uses its non-localizing initializers and the build
    /// doesn't extract them into the string catalog: this is a developer-only screen.
    private enum Constants {
        enum Labels {
            static let title = "Add Transactions"
            static let randomSection = "Random transactions"
            static let count = "Number of transactions"
            static let countPlaceholder = "1"
            static let minValue = "Min value"
            static let minPlaceholder = "0"
            static let maxValue = "Max value"
            static let maxPlaceholder = "1000"
            static let startDate = "Start date"
            static let endDate = "End date"
            static let tags = "Tags, comma-separated"
            static let incomes = "Incomes"
            static let expenses = "Expenses"
            static let transfers = "Transfers"
            static let splits = "Split transactions"
            static let create = "Create"
            static let fixtureSection = "Fixture"
            static let fixtureName = "Fixture name"
            static let fixturePlaceholder = "demo"
            static let loadFixture = "Load fixture"
            static let available = "Available: "
        }

        static let maxCount = 10_000
        static let numberFieldWidth: CGFloat = 80
    }
}
