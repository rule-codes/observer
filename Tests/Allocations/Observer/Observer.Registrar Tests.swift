#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Observer
    import Tagged
    import Testing

    extension Allocations {
        @Test
        func `Observer.Registrar.init() keeps its lock and the lifetime that ends its subscriptions`() {
            Self.record("Observer.Registrar.init()", expected: 2) { Benchmark.consume(Observer.Registrar()) }
        }

        @Test
        func `Observer.Registrar.willSet(_:) allocates nothing when no one subscribed`() {
            let registrar = Observer.Registrar()
            let property = Observer.Property.ID(1)
            Self.record("Observer.Registrar.willSet(_:)", expected: 0) { registrar.willSet(property) }
        }

        @Test
        func `Observer.Registrar.didSet(_:) allocates nothing when no one subscribed`() {
            let registrar = Observer.Registrar()
            let property = Observer.Property.ID(1)
            Self.record("Observer.Registrar.didSet(_:)", expected: 0) { registrar.didSet(property) }
        }

        @Test
        func `Observer.Registrar.mutate(of:_:) allocates nothing when no one subscribed`() {
            let registrar = Observer.Registrar()
            let property = Observer.Property.ID(1)
            Self.record("Observer.Registrar.mutate(of:_:)", expected: 0) {
                Benchmark.consume(registrar.mutate(of: property) { 1 })
            }
        }

        @Test
        func `Observer.Registrar.unsubscribe(_:) allocates nothing for an unknown subscription`() {
            let registrar = Observer.Registrar()
            let subscription = Observer.Subscription.ID(1)
            Self.record("Observer.Registrar.unsubscribe(_:)", expected: 0) { registrar.unsubscribe(subscription) }
        }

        @Test
        func `Observer.Registrar.subscribe(to:willSet:didSet:) keeps one entry in each of its two tables`() {
            let registrar = Observer.Registrar()
            let properties: Set<Observer.Property.ID> = [Observer.Property.ID(1)]
            Self.record("Observer.Registrar.subscribe(to:willSet:didSet:)", expected: 2) {
                Benchmark.consume(registrar.subscribe(to: properties))
            }
        }
    }
#endif
