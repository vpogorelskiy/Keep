import CoreDomain
import CoreUI
import Foundation
import SwiftUI

/// View model for category row display.
public struct CategoryRowViewModel: Identifiable, Equatable {
    // MARK: - Public Variables

    public let id: String
    public let name: String
    public let icon: String?
    public let level: Int

    // MARK: - Constructors

    public init(
        id: String,
        name: String,
        icon: String? = nil,
        level: Int
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.level = level
    }

    public init(from category: SpendingCategory, level: Int) {
        self.id = category.id
        self.name = category.name
        self.icon = category.icon
        self.level = level
    }

}
