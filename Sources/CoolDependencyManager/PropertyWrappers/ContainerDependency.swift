import Foundation

@propertyWrapper
public struct ContainerDependency<Container: DependencyContainerProtocol, T> {
    private let container: Container
    private let keyPath: KeyPath<Container, DependencyKey<T>>

    @MainActor
    public init(_ container: Container, _ keyPath: KeyPath<Container, DependencyKey<T>>) {
        self.container = container
        self.keyPath = keyPath
    }

    @MainActor
    public var wrappedValue: T {
        do {
            let key = container[keyPath: keyPath]
            return try container.get(key)
        } catch {
            assertionFailure("Failed to resolve dependency \(T.self): \(error.localizedDescription)")
            preconditionFailure(error.localizedDescription)
        }
    }
}

@propertyWrapper
public struct DirectDependency<T> {
    private let container: DependencyContainerProtocol
    private let key: DependencyKey<T>

    public init(_ container: DependencyContainerProtocol, key: DependencyKey<T>) {
        self.container = container
        self.key = key
    }

    @MainActor
    public var wrappedValue: T {
        do {
            return try container.get(key)
        } catch {
            assertionFailure("Failed to resolve dependency \(T.self): \(error.localizedDescription)")
            preconditionFailure(error.localizedDescription)
        }
    }
}

@propertyWrapper
public struct LazyDependency<Container: DependencyContainerProtocol, T> {
    private let container: Container
    private let keyPath: KeyPath<Container, DependencyKey<T>>
    private var cachedValue: T?

    public init(_ container: Container, _ keyPath: KeyPath<Container, DependencyKey<T>>) {
        self.container = container
        self.keyPath = keyPath
        cachedValue = nil
    }

    @MainActor
    public var wrappedValue: T {
        mutating get {
            if let cached = cachedValue {
                return cached
            }

            do {
                let key = container[keyPath: keyPath]
                let value = try container.get(key)
                cachedValue = value
                return value
            } catch {
                assertionFailure("Failed to resolve dependency \(T.self): \(error.localizedDescription)")
                preconditionFailure(error.localizedDescription)
            }
        }
    }
}
