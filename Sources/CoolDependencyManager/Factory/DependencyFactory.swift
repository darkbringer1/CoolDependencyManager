import Foundation

// MARK: - Factory Protocol

@MainActor
public protocol DependencyFactory {
    associatedtype Product

    var key: DependencyKey<Product> { get }
    var dependencies: [String] { get }

    @MainActor
    func create(with dependencies: [String: Any]) throws -> Product
}

// MARK: - Concrete Factory Implementations

public struct SimpleDependencyFactory<Product>: DependencyFactory {
    public let key: DependencyKey<Product>
    public let dependencies: [String]
    private let builder: @MainActor ([String: Any]) throws -> Product

    public init(
        key: DependencyKey<Product> = DependencyKey<Product>(),
        dependencies: [String] = [],
        builder: @escaping @MainActor ([String: Any]) throws -> Product
    ) {
        self.key = key
        self.dependencies = dependencies
        self.builder = builder
    }

    @MainActor
    public func create(with dependencies: [String: Any]) throws -> Product {
        try builder(dependencies)
    }
}

// MARK: - Factory with typed dependencies

public struct TypedDependencyFactory<Dependency1, Product>: DependencyFactory {
    public let key: DependencyKey<Product>
    public let dependencies: [String]
    private let builder: @MainActor (Dependency1) throws -> Product

    public init(
        key: DependencyKey<Product>,
        dependency1: DependencyKey<Dependency1>,
        builder: @escaping @MainActor (Dependency1) throws -> Product
    ) {
        self.key = key
        dependencies = [dependency1.name]
        self.builder = builder
    }

    @MainActor
    public func create(with dependencies: [String: Any]) throws -> Product {
        guard let dep1 = dependencies[self.dependencies[0]] as? Dependency1 else {
            throw DependencyContainerError.dependencyTypeMismatch(
                expected: String(reflecting: Dependency1.self),
                found: dependencies[self.dependencies[0]].map { String(reflecting: type(of: $0)) } ?? "nil"
            )
        }
        return try builder(dep1)
    }
}

public struct TypedDependencyFactory2<Dependency1, Dependency2, Product>: DependencyFactory {
    public let key: DependencyKey<Product>
    public let dependencies: [String]
    private let builder: @MainActor (Dependency1, Dependency2) throws -> Product

    public init(
        key: DependencyKey<Product>,
        dependency1: DependencyKey<Dependency1>,
        dependency2: DependencyKey<Dependency2>,
        builder: @escaping @MainActor (Dependency1, Dependency2) throws -> Product
    ) {
        self.key = key
        dependencies = [dependency1.name, dependency2.name]
        self.builder = builder
    }

    @MainActor
    public func create(with dependencies: [String: Any]) throws -> Product {
        guard let dep1 = dependencies[self.dependencies[0]] as? Dependency1 else {
            throw DependencyContainerError.dependencyTypeMismatch(
                expected: String(reflecting: Dependency1.self),
                found: dependencies[self.dependencies[0]].map { String(reflecting: type(of: $0)) } ?? "nil"
            )
        }
        guard let dep2 = dependencies[self.dependencies[1]] as? Dependency2 else {
            throw DependencyContainerError.dependencyTypeMismatch(
                expected: String(reflecting: Dependency2.self),
                found: dependencies[self.dependencies[1]].map { String(reflecting: type(of: $0)) } ?? "nil"
            )
        }
        return try builder(dep1, dep2)
    }
}

// MARK: - Type-erased Factory

@MainActor
public struct AnyDependencyFactory {
    public let productName: String
    public let dependencies: [String]
    public let keepAlive: Bool
    private let createFunction: @MainActor ([String: Any]) throws -> Any

    @MainActor
    public init(_ factory: some DependencyFactory) {
        productName = factory.key.name
        dependencies = factory.dependencies
        keepAlive = factory.key.keepAlive
        createFunction = { dependencies in
            try factory.create(with: dependencies)
        }
    }

    @MainActor
    public func create(with dependencies: [String: Any]) throws -> Any {
        try createFunction(dependencies)
    }
}
