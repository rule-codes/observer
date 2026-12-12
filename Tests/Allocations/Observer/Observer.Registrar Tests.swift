#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Observer
    import Testing

    extension Allocations {
        @Test
        func `Observer.Registrar.init() keeps its lock and the lifetime that ends its subscriptions`() {
            Self.record("Observer.Registrar.init()", expected: 2) { Benchmark.consume(Observer.Registrar()) }
        }
    }
#endif
