#if SwiftSyntax
    import Synchronization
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
            var counter = Counter()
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
            var counter = Counter()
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
    }
#endif
