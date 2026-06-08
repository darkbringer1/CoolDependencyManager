import Testing
@testable import CoolDependencyManager
#if canImport(Observation)
import Observation
#endif

extension DependencyContainer {
    var observableCounterService: DependencyKey<TestCounterService> {
        DependencyKey<TestCounterService>(name: "observableCounterService")
    }
}

#if canImport(Observation)
@available(macOS 14.0, iOS 17.0, *)
@MainActor
@Observable
final class ObservableDependencyViewModel {
    @ObservationIgnored
    @Dependency(\.observableCounterService)
    var counterService
}
#endif

@MainActor
@Suite
struct DependencyContainerTests {
    @Test func registerAndResolveKeepAlive() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "greeting", lifetime: .keepAlive)
        let factory = SimpleDependencyFactory(key: key) { _ in "Hello" }
        try container.registerFactory(factory)
        try container.buildAll()

        let resolved: String = try container.get(key)
        #expect(resolved == "Hello")
        container.reset()
    }

    @Test func registerAndResolveTransient() throws {
        let container = DependencyContainer.shared
        container.reset()

        var counter = 0
        let key = DependencyKey<Int>(name: "counter", lifetime: .transient)
        let factory = SimpleDependencyFactory(key: key) { _ in
            counter += 1
            return counter
        }
        try container.registerFactory(factory)
        try container.buildAll()

        let first: Int = try container.get(key)
        let second: Int = try container.get(key)
        #expect(first == 1)
        #expect(second == 2)
        container.reset()
    }

    @Test func duplicateRegistrationThrows() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "dup")
        let factory = SimpleDependencyFactory(key: key) { _ in "a" }
        try container.registerFactory(factory)

        #expect(throws: DependencyContainerError.self) {
            try container.registerFactory(factory)
        }
        container.reset()
    }

    @Test func overrideRegistration() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "val")
        let factory1 = SimpleDependencyFactory(key: key) { _ in "original" }
        let factory2 = SimpleDependencyFactory(key: key) { _ in "overridden" }

        try container.registerFactory(factory1)
        try container.registerFactory(factory2, override: true)
        try container.buildAll()

        let resolved: String = try container.get(key)
        #expect(resolved == "overridden")
        container.reset()
    }

    @Test func mockRegistration() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "mock-test")
        container.registerMock(key, "mocked-value")

        let factory = SimpleDependencyFactory(key: key) { _ in "real" }
        try container.registerFactory(factory)
        try container.buildAll()

        let resolved: String = try container.get(key)
        #expect(resolved == "mocked-value")
        container.reset()
    }

    @Test func resetClearsEverything() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "reset-test")
        let factory = SimpleDependencyFactory(key: key) { _ in "value" }
        try container.registerFactory(factory)
        try container.buildAll()

        container.reset()

        #expect(throws: DependencyContainerError.self) {
            _ = try container.get(key)
        }
    }

    @Test func tryResolveByKeyPath() throws {
        let container = DependencyContainer.shared
        container.reset()

        let key = DependencyKey<String>(name: "resolved-string")
        let factory = SimpleDependencyFactory(key: key) { _ in "resolved" }
        try container.registerFactory(factory)
        try container.buildAll()

        let resolved: String = try container.tryResolve(\.resolvedString)
        #expect(resolved == "resolved")
        container.reset()
    }

    #if canImport(Observation)
    @available(macOS 14.0, iOS 17.0, *)
    @Test func dependencyWrapperWorksWhenObservationIgnored() throws {
        let container = DependencyContainer.shared
        container.reset()
        TestCounterService.reset()

        let factory = SimpleDependencyFactory(key: container.observableCounterService) { _ in
            TestCounterService()
        }
        try container.registerFactory(factory)
        try container.buildAll()

        let viewModel = ObservableDependencyViewModel()

        #expect(viewModel.counterService.instanceId == 1)
        container.reset()
    }
    #endif
}

extension DependencyContainer {
    var resolvedString: DependencyKey<String> {
        DependencyKey<String>(name: "resolved-string")
    }
}

@Suite
struct DependencyGraphTests {
    @Test func topologicalSortLinear() {
        var graph = DependencyGraph()
        graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "B", to: "C")

        let sorted = graph.topologicalSort()
        #expect(sorted != nil)
        if let sorted {
            let indexA = sorted.firstIndex(of: "A")!
            let indexB = sorted.firstIndex(of: "B")!
            let indexC = sorted.firstIndex(of: "C")!
            #expect(indexA < indexB)
            #expect(indexB < indexC)
        }
    }

    @Test func cycleDetection() {
        var graph = DependencyGraph()
        graph.addEdge(from: "A", to: "B")
        graph.addEdge(from: "B", to: "A")

        let cycles = graph.detectCycles()
        #expect(!cycles.isEmpty)
        #expect(graph.topologicalSort() == nil)
    }
}
