import CoreUtilities
#if canImport(StoreKit) && canImport(UIKit)
import StoreKit
import UIKit
#endif

@MainActor
public final class AppReviewService {
    // MARK: - Public Variables

    /// The system review prompt was asked for during this launch. The support card on Overview
    /// doesn't show in the same session (ADR 0045).
    public private(set) var hasRequestedReviewThisSession = false

    // MARK: - Constructors

    public init(userDefaultsStorage: UserDefaultsStorageProtocol) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Public Methods

    public func handleTransactionAdded() {
        let count = userDefaultsStorage.appReviewTransactionsCreated + 1
        userDefaultsStorage.appReviewTransactionsCreated = count

        let lastRequested = userDefaultsStorage.appReviewLastRequestedAtCount
        let shouldRequest = lastRequested == 0 ? count >= 5 : (count - lastRequested) >= 10
        guard shouldRequest else { return }

        userDefaultsStorage.appReviewLastRequestedAtCount = count
        hasRequestedReviewThisSession = true
        requestReview()
    }

    // MARK: - Private Variables

    private var userDefaultsStorage: UserDefaultsStorageProtocol
}

// MARK: - Private Methods

private extension AppReviewService {
    func requestReview() {
        // TODO(KEEP-153): ask through Google Play's in-app review on Android.
        #if canImport(StoreKit) && canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
        else { return }
        SKStoreReviewController.requestReview(in: scene)
        #endif
    }
}
