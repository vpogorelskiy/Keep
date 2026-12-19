import Foundation
import Combine
import CoreDomain
@testable import Categories

/// Mock repository for testing category use cases
class MockCategoryRepository: CategoryRepository {
    var categories: [SpendingCategory] = [] {
        didSet {
            categoriesSubject.send(categories)
        }
    }
    var createdCategories: [SpendingCategory] = []
    var updatedCategories: [SpendingCategory] = []
    var deletedIds: [String] = []
    
    var shouldThrowError = false
    var error: Error?
    
    var categoriesPublisher: AnyPublisher<[SpendingCategory], Never> {
        categoriesSubject.eraseToAnyPublisher()
    }
    
    private let categoriesSubject = CurrentValueSubject<[SpendingCategory], Never>([])
    
    func getCategories() async throws -> [SpendingCategory] {
        if shouldThrowError, let error = error {
            throw error
        }
        return categories
    }
    
    func getTopLevelCategories() async throws -> [SpendingCategory] {
        if shouldThrowError, let error = error {
            throw error
        }
        return categories.filter { $0.isTopLevel }
    }
    
    func getSubcategories(parentId: String) async throws -> [SpendingCategory] {
        if shouldThrowError, let error = error {
            throw error
        }
        return categories.filter { $0.parentCategoryId == parentId }
    }
    
    func getCategory(id: String) async throws -> SpendingCategory? {
        if shouldThrowError, let error = error {
            throw error
        }
        return categories.first { $0.id == id }
    }
    
    func createCategory(_ category: SpendingCategory) async throws {
        if shouldThrowError, let error = error {
            throw error
        }
        createdCategories.append(category)
        categories.append(category)
        categoriesSubject.send(categories)
    }

    func createCategories(_ categories: [SpendingCategory]) async throws {
        for category in categories { try await createCategory(category) }
    }
    
    func restoreCategories(_ categories: [SpendingCategory]) async throws {
        try await createCategories(categories)
    }

    func updateCategory(_ category: SpendingCategory) async throws {
        if shouldThrowError, let error = error {
            throw error
        }
        updatedCategories.append(category)
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        }
        categoriesSubject.send(categories)
    }
    
    func deleteCategory(id: String) async throws {
        if shouldThrowError, let error = error {
            throw error
        }
        deletedIds.append(id)
        categories.removeAll { $0.id == id }
        categoriesSubject.send(categories)
    }
}
