#if SwiftSyntax
    import Synchronization
    import Testing

    @testable import Observer

    @Observable
    struct Counter {
        var x: Int = 0
        var y: Int = 0
    }

    enum `Observer.Tracking Tests` {}

    extension `Observer.Tracking Tests` {
        @Suite
        struct Test {
        }
    }

    extension `Observer.Tracking Tests`.Test {
        @Suite struct `Context Capture` {}

        @Suite struct `With Observer Tracking` {}

        @Suite struct `Token` {}
    }

    extension `Observer.Tracking Tests`.Test.`Context Capture` {

        @Test
        func `access outside Observer.Tracking.run is a no-op`() {

            let counter = Counter()
            Observer.Tracking.access(counter._$registrar, .init(0))

        }

        @Test
        func `frame is nil outside Observer.Tracking.run`() {
            #expect(Observer.Tracking.frame == nil)
        }
    }

    extension `Observer.Tracking Tests`.Test.`With Observer Tracking` {

        @Test
        func `onChange fires when a tracked property mutates`() {
            var counter = Counter()
            let fired = Atomic(false)

            let value = Observer.Tracking.run {
                counter.x
            } onChange: {
                fired.store(true, ordering: .relaxed)
            }
            #expect(value == 0)
            #expect(fired.load(ordering: .relaxed) == false)

            counter.x = 1
            #expect(fired.load(ordering: .relaxed) == true)
        }

        @Test
        func `onChange does NOT fire for untracked property mutation`() {
            var counter = Counter()
            let fired = Atomic(false)

            _ = Observer.Tracking.run {
                counter.x
            } onChange: {
                fired.store(true, ordering: .relaxed)
            }

            counter.y = 1
            #expect(fired.load(ordering: .relaxed) == false)
        }

        @Test
        func `onChange fires once even with multiple tracked mutations`() {
            var counter = Counter()
            let fireCount = Atomic(0)

            Observer.Tracking.run {
                _ = counter.x
                _ = counter.y
            } onChange: {
                fireCount.add(1, ordering: .relaxed)
            }

            counter.x = 1
            counter.y = 2
            counter.x = 3
            #expect(fireCount.load(ordering: .relaxed) == 1)
        }

        @Test
        func `repeated reads of same property dedupe to one subscription`() {
            var counter = Counter()
            let fireCount = Atomic(0)

            Observer.Tracking.run {
                _ = counter.x
                _ = counter.x
                _ = counter.x
            } onChange: {
                fireCount.add(1, ordering: .relaxed)
            }

            counter.x = 99
            #expect(fireCount.load(ordering: .relaxed) == 1)
        }

        @Test
        func `body return value is propagated`() {
            var counter = Counter()
            counter.x = 42

            let result = Observer.Tracking.run {
                counter.x * 2
            } onChange: {

            }
            #expect(result == 84)
        }

        @Test
        func `nested Observer.Tracking.run — inner and enclosing both record`() {
            var counter = Counter()
            let outerFired = Atomic(false)
            let innerFired = Atomic(false)

            _ = Observer.Tracking.run {

                return Observer.Tracking.run {
                    counter.x
                } onChange: {
                    innerFired.store(true, ordering: .relaxed)
                }
            } onChange: {
                outerFired.store(true, ordering: .relaxed)
            }

            counter.x = 1
            #expect(innerFired.load(ordering: .relaxed) == true)
            #expect(outerFired.load(ordering: .relaxed) == true)
        }

        @Test
        func `multiple registrars in one body`() {
            let a = Counter()
            var b = Counter()
            let fired = Atomic(false)

            Observer.Tracking.run {
                _ = a.x
                _ = b.y
            } onChange: {
                fired.store(true, ordering: .relaxed)
            }

            b.y = 1
            #expect(fired.load(ordering: .relaxed) == true)
        }
    }

    extension `Observer.Tracking Tests`.Test.Token {

        @Test
        func `Token unsubscribes on deinit`() {
            let registrar = Observer.Registrar()
            let fireCount = Atomic(0)

            do {
                let id = registrar.subscribe(
                    to: [.init(0)],
                    didSet: { _ in fireCount.add(1, ordering: .relaxed) }
                )
                _ = Observer.Subscription.Token(registrar, id)
            }

            registrar.didSet(.init(0))
            #expect(fireCount.load(ordering: .relaxed) == 0)
        }

        @Test
        func `Token detach disarms the deinit`() {
            let registrar = Observer.Registrar()
            let fireCount = Atomic(0)

            let detached: (Observer.Registrar, Observer.Subscription.ID)?
            do {
                let id = registrar.subscribe(
                    to: [.init(0)],
                    didSet: { _ in fireCount.add(1, ordering: .relaxed) }
                )
                var token = Observer.Subscription.Token(registrar, id)
                detached = token.detach()
            }

            registrar.didSet(.init(0))
            #expect(fireCount.load(ordering: .relaxed) == 1)

            if let (r, id) = detached { r.unsubscribe(id) }
        }

        @Test
        func `Token detach twice returns nil the second time`() {
            let registrar = Observer.Registrar()
            let id = registrar.subscribe(to: [.init(0)])
            var token = Observer.Subscription.Token(registrar, id)

            let first = token.detach()
            let second = token.detach()
            #expect(first != nil)
            #expect(second == nil)

            if let (r, id) = first { r.unsubscribe(id) }
        }
    }
#endif
