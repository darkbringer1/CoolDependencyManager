import Foundation

@MainActor
public final class DependencyScope {
    public let id: String
    unowned let container: DependencyContainer

    public init(id: String = UUID().uuidString, container: DependencyContainer) {
        self.id = id
        self.container = container
    }
}
