import Automerge
import Foundation

/// Copies and compares Automerge subtrees, possibly across documents.
enum AutomergeTree {
    /// Puts `value` (read from `source`) into `target[obj][key]`, deep-copying objects.
    static func put(_ value: Value, from source: Document, into target: Document, obj: ObjId, key: String) throws {
        switch value {
        case .Scalar(let scalar):
            try target.put(obj: obj, key: key, value: scalar)
        case .Object(let sourceChild, let type):
            let targetChild = try target.putObject(obj: obj, key: key, ty: type)
            try copy(type, from: source, sourceChild, to: target, targetChild)
        }
    }

    /// Copies the contents of `sourceObj` into the empty object `targetObj` of the same type.
    static func copy(_ type: ObjType, from source: Document, _ sourceObj: ObjId, to target: Document, _ targetObj: ObjId) throws {
        switch type {
        case .Map:
            for key in source.keys(obj: sourceObj) {
                guard let value = try source.get(obj: sourceObj, key: key) else { continue }
                try put(value, from: source, into: target, obj: targetObj, key: key)
            }
        case .List:
            for index in 0..<source.length(obj: sourceObj) {
                guard let value = try source.get(obj: sourceObj, index: index) else { continue }
                switch value {
                case .Scalar(let scalar):
                    try target.insert(obj: targetObj, index: index, value: scalar)
                case .Object(let sourceChild, let childType):
                    let targetChild = try target.insertObject(obj: targetObj, index: index, ty: childType)
                    try copy(childType, from: source, sourceChild, to: target, targetChild)
                }
            }
        case .Text:
            try target.updateText(obj: targetObj, value: source.text(obj: sourceObj))
        }
    }

    /// Deep equality of two objects of the same type, possibly in different documents.
    static func isEqual(_ type: ObjType, _ source: Document, _ sourceObj: ObjId, _ target: Document, _ targetObj: ObjId) throws -> Bool {
        switch type {
        case .Map:
            let keys = source.keys(obj: sourceObj)
            guard Set(keys) == Set(target.keys(obj: targetObj)) else { return false }
            for key in keys {
                let equal = try isEqual(
                    try source.get(obj: sourceObj, key: key), source,
                    try target.get(obj: targetObj, key: key), target
                )
                guard equal else { return false }
            }
            return true
        case .List:
            let length = source.length(obj: sourceObj)
            guard length == target.length(obj: targetObj) else { return false }
            for index in 0..<length {
                let equal = try isEqual(
                    try source.get(obj: sourceObj, index: index), source,
                    try target.get(obj: targetObj, index: index), target
                )
                guard equal else { return false }
            }
            return true
        case .Text:
            return try source.text(obj: sourceObj) == target.text(obj: targetObj)
        }
    }
}

// MARK: - Private Methods

private extension AutomergeTree {
    static func isEqual(_ lhs: Value?, _ source: Document, _ rhs: Value?, _ target: Document) throws -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            return true
        case (.Scalar(let left)?, .Scalar(let right)?):
            return left == right
        case (.Object(let left, let leftType)?, .Object(let right, let rightType)?):
            guard leftType == rightType else { return false }
            return try isEqual(leftType, source, left, target, right)
        default:
            return false
        }
    }
}
