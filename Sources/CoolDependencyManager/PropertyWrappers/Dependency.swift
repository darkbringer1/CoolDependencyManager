import Foundation

@propertyWrapper
public struct Dependency<P> {
    @MainActor
    public var wrappedValue: P {
        do {
            return try tryGet()
        } catch {
            assertionFailure(error.localizedDescription)
            preconditionFailure(error.localizedDescription)
        }
    }

    @MainActor
    public func tryGet() throws -> P {
        try container().get(key)
    }

    let container: () -> DependencyContainerProtocol
    let key: DependencyKey<P>

    @MainActor
    public init(
        container: @autoclosure @escaping () -> DependencyContainer = DependencyContainer.shared,
        _ keyPath: KeyPath<DependencyContainer, DependencyKey<P>>
    ) {
        self.container = container
        key = DependencyContainer.shared[keyPath: keyPath]
    }

    @MainActor
    public init<Container: DependencyContainerProtocol>(
        container: @autoclosure @escaping () -> Container,
        _ keyPath: KeyPath<Container, DependencyKey<P>>
    ) {
        self.container = container
        key = Container.shared[keyPath: keyPath]
    }
}

@propertyWrapper
public struct ScopedDependency<P> {
    private let container: DependencyContainer
    private let key: DependencyKey<P>
    private let scopeProvider: () -> DependencyScope

    @MainActor
    public var wrappedValue: P {
        do {
            return try container.get(key, scope: scopeProvider())
        } catch {
            assertionFailure(error.localizedDescription)
            preconditionFailure(error.localizedDescription)
        }
    }

    @MainActor
    public init(
        _ container: DependencyContainer = .shared,
        scope: @escaping () -> DependencyScope,
        _ keyPath: KeyPath<DependencyContainer, DependencyKey<P>>
    ) {
        self.container = container
        self.scopeProvider = scope
        self.key = container[keyPath: keyPath]
    }
}
