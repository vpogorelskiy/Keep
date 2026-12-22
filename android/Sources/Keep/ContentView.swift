import SwiftUI
import Transactions

struct ContentView: View {
    // MARK: - Constructors

    init() {
        DemoServices.register()
        _viewModel = State(wrappedValue: DemoServices.makeListViewModel())
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            TransactionsScreen(viewModel: viewModel)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            toggleLargeData()
                        } label: {
                            Text(verbatim: isLarge ? "Demo" : "10k")
                        }
                    }
                }
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: TransactionsViewModel
    @State private var isLarge = false

    // MARK: - Constants

    private enum Constants {
        static let largeCount = 10_000
    }
}

// MARK: - Private Methods

private extension ContentView {
    func toggleLargeData() {
        isLarge.toggle()
        DemoServices.transactions.replaceAll(
            with: isLarge ? DemoData.manyTransactions(count: Constants.largeCount) : DemoData.transactions
        )
    }
}
