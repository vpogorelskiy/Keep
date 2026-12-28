import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import SwiftUI
import TransactionsApi

/// The sheet of the "+" tab until the transaction form is on Android.
///
/// A debug build can add a sample expense here, to write something through the shared storage.
struct AddPlaceholderScreen: View {
    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Image(icon: Icons.AppUI.Tab.add)
                .font(.largeTitle)
                .foregroundStyle(AppColors.Text.secondary)
            #if DEBUG
            Button {
                Task { await addSample() }
            } label: {
                Text(verbatim: "Add sample transaction")
            }
            #endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Private Variables

    @Environment(\.dismiss) private var dismiss

    // MARK: - Constants

    private enum Constants {
        static let sampleAmount: Amount = 12.5
    }
}

// MARK: - Private Methods

#if DEBUG
private extension AddPlaceholderScreen {
    func addSample() async {
        do {
            let accounts = try await Container.shared.accountRepository().getAccounts()
            let categories = try await Container.shared.categoryRepository().getCategories()
            guard let account = accounts.first, let category = categories.first(where: { $0.type == .expense }) else {
                Logger.shared.error("[AddPlaceholderScreen] no account or expense category to add a sample to")
                return
            }
            try await Container.shared.createTransactionUseCase().execute(transaction: CoreDomain.Transaction(
                type: .expense,
                fromAmount: Constants.sampleAmount,
                fromAccountId: account.id,
                categoryId: category.id,
                description: "Sample",
                date: Date()
            ))
            dismiss()
        } catch {
            Logger.shared.error("[AddPlaceholderScreen] adding the sample failed: \(error)")
        }
    }
}
#endif
