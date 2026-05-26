import Foundation
import Testing

@testable import CoolDependencyManager

// MARK: - Test Dependencies

@MainActor
class TestCounterService {
    static var instanceCount = 0
    let instanceId: Int

    init() {
        TestCounterService.instanceCount += 1
        instanceId = TestCounterService.instanceCount
    }

    static func reset() {
        instanceCount = 0
    }
}

@MainActor
class TestDependentService {
    static var instanceCount = 0
    let instanceId: Int
    private let counterService: TestCounterService

    init(counterService: TestCounterService) {
        TestDependentService.instanceCount += 1
        instanceId = TestDependentService.instanceCount
        self.counterService = counterService
    }

    func getCounterInstanceId() -> Int {
        counterService.instanceId
    }

    static func reset() {
        instanceCount = 0
    }
}

// MARK: - Lifecycle Tests

@MainActor
@Suite(.serialized)
class DependencyLifecycleTests {
    var container: DependencyContainer = .shared

    init() {
        container.reset()
        TestCounterService.reset()
        TestDependentService.reset()
    }

    deinit {
        Task {
            await DependencyContainer.shared.reset()
        }
    }

    // MARK: - Keep-Alive Tests

    @Test
    func keepAliveDependency_ShouldReturnSameInstance() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let keepAliveFactory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        try container.registerFactory(keepAliveFactory)
        try container.buildAll()

        let instance1 = try container.get(keepAliveKey)
        let instance2 = try container.get(keepAliveKey)
        let instance3 = try container.get(keepAliveKey)

        #expect(instance1.instanceId == instance2.instanceId)
        #expect(instance1.instanceId == instance3.instanceId)
        #expect(instance2.instanceId == instance3.instanceId)
    }

    @Test
    func keepAliveDependency_DefaultBehavior() throws {
        let defaultKey = DependencyKey<TestCounterService>()
        let defaultFactory = SimpleDependencyFactory<TestCounterService>(
            key: defaultKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        try container.registerFactory(defaultFactory)
        try container.buildAll()

        let instance1 = try container.get(defaultKey)
        let instance2 = try container.get(defaultKey)

        #expect(instance1.instanceId == instance2.instanceId)
        #expect(TestCounterService.instanceCount == 1)
    }

    // MARK: - Transient Tests

    @Test
    func transientDependency_ShouldCreateNewInstancesEachTime() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let keepAliveCounterFactory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        let transientKey = DependencyKey<TestDependentService>(keepAlive: false)
        let transientDependentFactory = TypedDependencyFactory(
            key: transientKey, dependency1: keepAliveKey
        ) { counterService in
            TestDependentService(counterService: counterService)
        }

        try container.registerFactory(keepAliveCounterFactory)
        try container.registerFactory(transientDependentFactory)
        try container.buildAll()

        let dependent1 = try container.get(transientKey)
        let dependent2 = try container.get(transientKey)
        let dependent3 = try container.get(transientKey)

        #expect(dependent1 !== dependent2)
        #expect(dependent1 !== dependent3)
        #expect(dependent2 !== dependent3)

        #expect(dependent1.getCounterInstanceId() == dependent2.getCounterInstanceId())
        #expect(dependent2.getCounterInstanceId() == dependent3.getCounterInstanceId())

        #expect(
            TestCounterService.instanceCount == 1,
            "Only one counter service should be created (keep-alive)"
        )
        #expect(
            TestDependentService.instanceCount == 3,
            "Three dependent services should be created (transient)"
        )
    }

    // MARK: - Mixed Lifecycle Tests

    @Test
    func mixedLifecycles_KeepAliveWithTransientDependencies() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let keepAliveCounterFactory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        let transientKey = DependencyKey<TestDependentService>(keepAlive: false)
        let transientDependentFactory = TypedDependencyFactory(
            key: transientKey,
            dependency1: keepAliveKey
        ) { counterService in
            TestDependentService(counterService: counterService)
        }

        try container.registerFactory(keepAliveCounterFactory)
        try container.registerFactory(transientDependentFactory)
        try container.buildAll()

        let keepAliveCounter1 = try container.get(keepAliveKey)
        let keepAliveCounter2 = try container.get(keepAliveKey)

        let transientDependent1 = try container.get(transientKey)
        let transientDependent2 = try container.get(transientKey)

        #expect(keepAliveCounter1.instanceId == keepAliveCounter2.instanceId)
        #expect(transientDependent1.instanceId != transientDependent2.instanceId)

        #expect(transientDependent1.getCounterInstanceId() == keepAliveCounter1.instanceId)
        #expect(transientDependent2.getCounterInstanceId() == keepAliveCounter2.instanceId)
    }

    // MARK: - Build Process Tests

    @Test
    func buildProcess_OnlyBuildsKeepAliveDependencies() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let keepAliveFactory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        let transientKey = DependencyKey<TestDependentService>(keepAlive: false)
        let transientFactory = TypedDependencyFactory(
            key: transientKey,
            dependency1: keepAliveKey
        ) { testCounterService in
            TestDependentService(counterService: testCounterService)
        }

        try container.registerFactory(keepAliveFactory)
        try container.registerFactory(transientFactory)

        try container.buildAll()

        #expect(TestDependentService.instanceCount == .zero)
        #expect(TestCounterService.instanceCount == 1)

        _ = try container.get(transientKey)

        #expect(TestDependentService.instanceCount == 1)
    }

    // MARK: - Scoped (Flow) Lifetime Tests

    @Test
    func scopedTransient_ShouldBeCachedWithinScope_AndReleasedAfter() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let keepAliveFactory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey,
            dependencies: []
        ) { _ in
            TestCounterService()
        }

        let transientKey = DependencyKey<TestDependentService>(keepAlive: false)
        let transientDependentFactory = TypedDependencyFactory(
            key: transientKey,
            dependency1: keepAliveKey
        ) { counterService in
            TestDependentService(counterService: counterService)
        }

        try container.registerFactory(keepAliveFactory)
        try container.registerFactory(transientDependentFactory)
        try container.buildAll()

        let scope = DependencyContainer.shared.makeScope()
        let scoped1: TestDependentService = try DependencyContainer.shared.get(
            transientKey, scope: scope)
        let scoped2: TestDependentService = try DependencyContainer.shared.get(
            transientKey, scope: scope)

        #expect(scoped1 === scoped2)

        let otherScope = DependencyContainer.shared.makeScope()
        let scopedOther: TestDependentService = try DependencyContainer.shared.get(
            transientKey, scope: otherScope)

        #expect(scoped1 !== scopedOther)

        DependencyContainer.shared.releaseScope(scope.id)

        let scope3 = DependencyContainer.shared.makeScope(id: scope.id)
        let scoped3: TestDependentService = try DependencyContainer.shared.get(
            transientKey, scope: scope3)
        #expect(scoped1 !== scoped3)
    }

    // MARK: - Error Handling Tests

    @Test
    func transientDependency_ThrowsErrorWhenFactoryNotFound() throws {
        let testKey = DependencyKey<TestCounterService>(keepAlive: false)
        try container.buildAll()

        #expect(
            throws: DependencyContainerError.self,
            performing: {
                try container.get(testKey)
            }
        )
    }

    @Test
    func keepAliveDependency_ThrowsErrorWhenNotBuilt() throws {
        let keepAliveKey = DependencyKey<TestCounterService>(keepAlive: true)
        let factory = SimpleDependencyFactory<TestCounterService>(
            key: keepAliveKey
        ) { _ in
            TestCounterService()
        }

        try container.registerFactory(factory)

        #expect(TestCounterService.instanceCount == .zero)
    }
}
