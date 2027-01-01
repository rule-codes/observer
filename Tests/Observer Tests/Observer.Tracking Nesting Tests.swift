#if SwiftSyntax
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    @testable import Observer

    enum `Observer.Tracking Nesting Tests` {}

    extension `Observer.Tracking Nesting Tests` {
        @Suite
        struct Test {}
    }

    extension `Observer.Tracking Nesting Tests`.Test {

        @Test
        func `an enclosing tracking is told of a change to what a nested tracking read`() {
            let counter = Counter()
            let outer = Atomic(0)
            let inner = Atomic(0)
            Observer.Tracking.run {
                Observer.Tracking.run {
                    _ = counter.x
                } onChange: {
                    inner.add(1, ordering: .relaxed)
                }
            } onChange: {
                outer.add(1, ordering: .relaxed)
            }
            counter.x = 1
            #expect(inner.load(ordering: .relaxed) == 1)
            #expect(outer.load(ordering: .relaxed) == 1)
        }

        @Test
        func `a nested tracking is not told of what only the enclosing tracking read`() {
            let counter = Counter()
            let outer = Atomic(0)
            let inner = Atomic(0)
            Observer.Tracking.run {
                _ = counter.y
                Observer.Tracking.run {
                    _ = counter.x
                } onChange: {
                    inner.add(1, ordering: .relaxed)
                }
            } onChange: {
                outer.add(1, ordering: .relaxed)
            }
            counter.y = 1
            #expect(inner.load(ordering: .relaxed) == 0)
            #expect(outer.load(ordering: .relaxed) == 1)
        }

        @Test(.hang)
        func `a tracking in the body of a task group can start a child, and hears of what it read itself`() async {
            let registrar = Observer.Registrar()
            let fired = Atomic(0)
            let sum = await withTaskGroup(of: Int.self) { group in
                Observer.Tracking.run {
                    Observer.Tracking.access(registrar, .init(0))
                    group.addTask { 1 }
                } onChange: {
                    fired.add(1, ordering: .relaxed)
                }
                group.addTask { 2 }
                return await group.reduce(0, +)
            }
            #expect(sum == 3)
            registrar.mutate(of: .init(0)) {}
            #expect(fired.load(ordering: .relaxed) == 1)
        }
    }
#endif
