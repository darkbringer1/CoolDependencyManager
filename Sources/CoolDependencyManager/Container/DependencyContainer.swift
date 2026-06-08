import Foundation

@MainActor
public protocol DependencyContainerProtocol {
    @MainActor
    static var shared: Self { get }

    func get<Product>(
        _ dependencyKey: DependencyKey<Product>
    ) throws -> Product
}

public extension DependencyContainerProtocol {
    @MainActor
    func tryResolve<Product>(
        _ keyPath: KeyPath<Self, DependencyKey<Product>>
    ) throws -> Product {
        try get(self[keyPath: keyPath])
    }

    @MainActor
    func resolve<Product>(
        _ keyPath: KeyPath<Self, DependencyKey<Product>>
    ) -> Product {
        do {
            return try tryResolve(keyPath)
        } catch {
            assertionFailure(error.localizedDescription)
            preconditionFailure(error.localizedDescription)
        }
    }
}

@preconcurrency
public final class DependencyContainer: DependencyContainerProtocol, @unchecked Sendable {
    public static let shared: DependencyContainer = .init()

    private init() {}

    // MARK: - Storage

    private var factories: [String: AnyDependencyFactory] = [:]
    private var builtDependencies: [String: Any] = [:]
    private var dependencyGraph = DependencyGraph()
    private var isBuilt = false
    private var scopedDependencies: [String: [String: Any]] = [:]
    private var scopeStack: [DependencyScope] = []

    // MARK: - Factory Registration

    public func registerFactory(_ factory: some DependencyFactory, override: Bool = false) throws {
        let productName = factory.key.name

        guard override || factories[productName] == nil else {
            throw DependencyContainerError.factoryAlreadyRegistered(name: productName)
        }
        isBuilt = false
        factories[productName] = AnyDependencyFactory(factory)

        dependencyGraph.addVertex(productName)
        for dependency in factory.dependencies {
            dependencyGraph.addEdge(from: dependency, to: productName)
        }
    }

    // MARK: - Simple Registration (backward compatibility)

    private func register<Product>(_ value: Product) {
        let key = DependencyKey<Product>(typeOf: value)
        builtDependencies[key.name] = value
    }

    // MARK: - Dependency Resolution

    public func get<Product>(_ dependencyKey: DependencyKey<Product>) throws -> Product {
        if !isBuilt {
            try buildAll()
        }

        switch dependencyKey.lifetime {
        case .keepAlive:
            guard let product = builtDependencies[dependencyKey.name] as? Product else {
                throw DependencyContainerError.productNotFound(name: dependencyKey.name)
            }
            return product
        case .transient:
            return try createTransientDependency(dependencyKey)
        case .flow:
            guard let currentScope = scopeStack.last else {
                assertionFailure(
                    "Attempted to resolve flow-scoped dependency without an active scope: \(dependencyKey.name)"
                )
                return try createTransientDependency(dependencyKey)
            }
            return try get(dependencyKey, scope: currentScope)
        }
    }

    // MARK: - Scoped Resolution

    @MainActor
    public func get<Product>(
        _ dependencyKey: DependencyKey<Product>,
        scope: DependencyScope
    ) throws -> Product {
        if !isBuilt {
            try buildAll()
        }
        if dependencyKey.keepAlive {
            return try get(dependencyKey)
        }

        if let scoped = scopedDependencies[scope.id]?[dependencyKey.name] as? Product {
            return scoped
        }

        let instance: Product = try createTransientDependency(dependencyKey, scope: scope)
        var scopeCache = scopedDependencies[scope.id] ?? [:]
        scopeCache[dependencyKey.name] = instance
        scopedDependencies[scope.id] = scopeCache
        return instance
    }

    // MARK: - Transient Dependency Creation

    @MainActor
    private func createTransientDependency<Product>(
        _ dependencyKey: DependencyKey<Product>,
        scope: DependencyScope? = nil
    ) throws -> Product {
        let any = try resolveAny(name: dependencyKey.name, scope: scope)
        guard let product = any as? Product else {
            throw DependencyContainerError.productNotFound(name: dependencyKey.name)
        }
        return product
    }

    // MARK: - Dependency Resolution Logic

    @MainActor
    private func resolveAny(name: String, scope: DependencyScope?) throws -> Any {
        if let global = builtDependencies[name] {
            return global
        }

        if let scope, let cached = scopedDependencies[scope.id]?[name] {
            return cached
        }

        guard let factory = factories[name] else {
            throw DependencyContainerError.productNotFound(name: name)
        }

        var dependencies: [String: Any] = [:]
        for dependencyName in factory.dependencies {
            dependencies[dependencyName] = try resolveAny(name: dependencyName, scope: scope)
        }

        let product = try factory.create(with: dependencies)

        if factory.keepAlive {
            builtDependencies[name] = product
        } else if let scope {
            var cache = scopedDependencies[scope.id] ?? [:]
            cache[name] = product
            scopedDependencies[scope.id] = cache
        }

        return product
    }

    // MARK: - Build

    public func buildAll() throws {
        let cycles = dependencyGraph.detectCycles()
        if !cycles.isEmpty {
            throw DependencyContainerError.circularDependencyDetected(cycles: cycles)
        }

        guard let buildOrder = dependencyGraph.topologicalSort() else {
            throw DependencyContainerError.circularDependencyDetected(
                cycles: dependencyGraph.detectCycles())
        }

        for productName in buildOrder where builtDependencies[productName] == nil {
            if let factory = factories[productName], factory.keepAlive {
                try buildDependency(productName)
            }
        }

        isBuilt = true
    }

    @MainActor
    private func buildDependency(_ productName: String) throws {
        guard let factory = factories[productName] else {
            return
        }

        guard factory.keepAlive else {
            return
        }

        var dependencies: [String: Any] = [:]
        for dependencyName in factory.dependencies {
            guard let dependency = builtDependencies[dependencyName] else {
                throw DependencyContainerError.dependencyNotRegistered(
                    name: dependencyName,
                    requiredBy: productName
                )
            }
            dependencies[dependencyName] = dependency
        }

        let product = try factory.create(with: dependencies)
        builtDependencies[productName] = product
    }

    // MARK: - Utilities

    public func reset() {
        factories.removeAll()
        builtDependencies.removeAll()
        scopedDependencies.removeAll()
        scopeStack.removeAll()
        dependencyGraph = DependencyGraph()
        isBuilt = false
    }

    public func registerMock<T>(_ key: DependencyKey<T>, _ instance: T) {
        builtDependencies[key.name] = instance
    }

    // MARK: - Scope Management

    @MainActor
    public func makeScope(id: String = UUID().uuidString) -> DependencyScope {
        DependencyScope(id: id, container: self)
    }

    public func releaseScope(_ id: String) {
        scopedDependencies[id] = nil
    }

    public func pushScope(_ scope: DependencyScope) {
        scopeStack.append(scope)
    }

    public func popScope(_ scope: DependencyScope) {
        guard scopeStack.last?.id == scope.id else { return }
        _ = scopeStack.popLast()
    }

    public func withScope<R>(_ body: (DependencyScope) throws -> R) rethrows -> R {
        let scope = makeScope()
        pushScope(scope)
        defer { popScope(scope) }
        return try body(scope)
    }
}
