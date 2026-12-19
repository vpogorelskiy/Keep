import CoreUtilities
import Foundation

// MARK: - Protocol

protocol ReflectedHeadsStoring {
    /// The document heads the local store last reflected, as `Set<ChangeHash>.raw()` bytes.
    var reflectedHeads: Data? { get nonmutating set }
}

// MARK: - Implementation

/// Remembers which version of the document the local store matches.
///
/// With it, changes that reached the file while the app wasn't running can be found at launch. Heads
/// older than the local store are harmless, because re-reading an entity changes nothing. Newer ones
/// would hide changes, so they are saved only after an apply.
struct ReflectedHeadsStore {
    // MARK: - Constructors

    init(userDefaultsStorage: UserDefaultsStorageProtocol = UserDefaultsStorage()) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
}

// MARK: - ReflectedHeadsStoring

extension ReflectedHeadsStore: ReflectedHeadsStoring {
    var reflectedHeads: Data? {
        get { userDefaultsStorage.value(forKey: .documentReflectedHeads) }
        nonmutating set { userDefaultsStorage.set(newValue, forKey: .documentReflectedHeads) }
    }
}
