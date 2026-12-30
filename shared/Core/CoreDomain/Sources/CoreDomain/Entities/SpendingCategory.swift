import Foundation

/// Represents a transaction category.
public struct SpendingCategory: Identifiable, Codable, Hashable {
    // MARK: - Public Variables

    public let id: String
    public var name: String
    public var parentCategoryId: String?
    public var icon: String?
    public var type: CategoryType

    // MARK: - Constructors

    public init(
        id: String = UUID().uuidString,
        name: String,
        parentCategoryId: String? = nil,
        icon: String? = nil,
        type: CategoryType = .expense
    ) {
        self.id = id
        self.name = name
        self.parentCategoryId = parentCategoryId
        self.icon = icon
        self.type = type
    }

    // MARK: - Codable (legacy documents without `type` decode as `.expense`)

    private enum CodingKeys: String, CodingKey {
        case id, name, parentCategoryId, icon, type
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        parentCategoryId = try container.decodeIfPresent(String.self, forKey: .parentCategoryId)
        icon = try container.decodeIfPresent(String.self, forKey: .icon)
        type = try container.decodeIfPresent(CategoryType.self, forKey: .type) ?? .expense
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(parentCategoryId, forKey: .parentCategoryId)
        try container.encodeIfPresent(icon, forKey: .icon)
        try container.encode(type, forKey: .type)
    }

    // MARK: - Public Methods

    public var isTopLevel: Bool {
        parentCategoryId == nil
    }

    public var isSubcategory: Bool {
        parentCategoryId != nil
    }
}
