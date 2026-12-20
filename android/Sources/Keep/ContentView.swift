import SwiftUI

struct ContentView: View {
    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Constants.spacing) {
            Text(verbatim: "Keep")
                .font(.largeTitle)
            Text(verbatim: "Android shell (KEEP-129)")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let spacing = 8.0
    }
}
