#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Observer
    import Tagged
    import Testing

    extension Allocations {
        @Test
        func `Observer.Tracking.run(_:onChange:) keeps its frame`() {
            Self.record("Observer.Tracking.run(_:onChange:)", expected: 1) {
                Benchmark.consume(Observer.Tracking.run({ 1 }, onChange: {}))
            }
        }

        @Test
        func `Observer.Tracking.access(_:_:) allocates nothing outside a run`() {
            let registrar = Observer.Registrar()
            let property = Observer.Property.ID(1)
            Self.record("Observer.Tracking.access(_:_:)", expected: 0) {
                Observer.Tracking.access(registrar, property)
            }
        }

        @Test
        func `Observer.Subscription.Token.init(_:_:) allocates nothing`() {
            let registrar = Observer.Registrar()
            let subscription = Observer.Subscription.ID(1)
            Self.record("Observer.Subscription.Token.init(_:_:)", expected: 0) {
                var token = Observer.Subscription.Token(registrar, subscription)
                _ = token.detach()
            }
        }

        @Test
        func `Observer.Subscription.Token.detach() allocates nothing`() {
            let registrar = Observer.Registrar()
            let subscription = Observer.Subscription.ID(1)
            var token = Observer.Subscription.Token(registrar, subscription)
            Self.record("Observer.Subscription.Token.detach()", expected: 0) {
                Benchmark.consume(token.detach() == nil)
            }
        }
    }
#endif
