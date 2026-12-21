#if SwiftSyntax
    import Synchronization
    import Testing

    @testable import Observer

    @Observable
    final class Inferred {
        var count = 0
        var name = "Ada"
    }

    enum `Observer.Tracking Inferred Tests` {}

    extension `Observer.Tracking Inferred Tests` {
        @Suite struct `Properties without a type annotation are tracked` {}
    }

    extension `Observer.Tracking Inferred Tests`.`Properties without a type annotation are tracked` {
        @Test
        func `a change to an inferred property reaches the tracker`() {
            let subject = Inferred()
            let changed = Atomic(false)
            _ = Observer.Tracking.run({ subject.count }, onChange: { changed.store(true, ordering: .relaxed) })
            subject.name = "Grace"
            #expect(changed.load(ordering: .relaxed) == false)
            subject.count = 1
            #expect(changed.load(ordering: .relaxed) == true)
            #expect(subject.count == 1)
            #expect(subject.name == "Grace")
        }
    }
#endif
