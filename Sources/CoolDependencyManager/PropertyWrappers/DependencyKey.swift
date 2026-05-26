import Foundation

public enum DependencyLifetime {
    case keepAlive
    case transient
    case flow
}

public struct DependencyKey<Product> {
    public let name: String
    public var lifetime: DependencyLifetime = .keepAlive

    public var keepAlive: Bool {
        get { lifetime == .keepAlive }
        set { lifetime = newValue ? .keepAlive : .transient }
    }

    public init(name: String, lifetime: DependencyLifetime = .keepAlive) {
        self.name = name
        self.lifetime = lifetime
    }

    public init(type: Product.Type = Product.self, keepAlive: Bool = true) {
        let name = String(reflecting: type)
        self.init(name: name, lifetime: keepAlive ? .keepAlive : .transient)
    }

    public init(type: Product.Type = Product.self, lifetime: DependencyLifetime) {
        let name = String(reflecting: type)
        self.init(name: name, lifetime: lifetime)
    }

    public init(typeOf product: Product, keepAlive: Bool = true) {
        self.init(type: type(of: product), keepAlive: keepAlive)
    }

    public init(typeOf product: Product, lifetime: DependencyLifetime) {
        self.init(type: type(of: product), lifetime: lifetime)
    }
}
