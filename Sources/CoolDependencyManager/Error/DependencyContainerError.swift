import Foundation

public enum DependencyContainerError: Error, LocalizedError {
    case productNotFound(name: String)
    case dependencyTypeMismatch(expected: String, found: String)
    case factoryAlreadyRegistered(name: String)
    case circularDependencyDetected(cycles: [[String]])
    case dependencyNotRegistered(name: String, requiredBy: String)

    public var errorDescription: String? {
        switch self {
        case let .productNotFound(name):
            "Product '\(name)' not found in dependency container"
        case let .dependencyTypeMismatch(expected, found):
            "Dependency type mismatch: expected '\(expected)', found '\(found)'"
        case let .factoryAlreadyRegistered(name):
            "Factory for '\(name)' is already registered"
        case let .circularDependencyDetected(cycles):
            "Circular dependency detected: \(cycles.map { $0.joined(separator: " -> ") }.joined(separator: ", "))"
        case let .dependencyNotRegistered(name, requiredBy):
            "Dependency '\(name)' not registered, required by '\(requiredBy)'"
        }
    }
}
