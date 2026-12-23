#if SwiftSyntax
    import _Concurrency
    import Lock

    extension Observer.Tracking.Loop {

        @usableFromInline final class Core: Sendable {

            // SAFETY: never written after init, and called only by `run`, which is isolated to the actor the
            // closure was handed over on.
            nonisolated(unsafe) private let apply: () -> Void

            #if hasFeature(Embedded)
                private let isolation: (any Actor)?
            #else
                private weak let isolation: (any Actor)?
            #endif

            private let changes: AsyncStream<Void>.Continuation

            // SAFETY: the loop is ended on any thread and in synchronous code, a deinit included, while a run
            // may be arming it; the lock is held only to change or read the two values.
            private let state: Lock<(pending: Observer.Tracking.Pending?, isEnded: Bool)>

            init(
                isolation: isolated any Actor,
                changes: AsyncStream<Void>.Continuation,
                _ apply: @escaping () -> Void
            ) {
                unsafe self.apply = apply
                self.isolation = isolation
                self.changes = changes
                self.state = Lock((pending: nil, isEnded: false))
            }
        }
    }

    extension Observer.Tracking.Loop.Core {

        func run(isolation: isolated any Actor, within enclosing: Observer.Tracking.Frame? = nil) {
            guard !state.withLock({ $0.isEnded }) else { return }
            let (_, accesses) = unsafe Observer.Tracking.record(within: enclosing, apply)
            guard !accesses.isEmpty else { return }

            let pending = Observer.Tracking._installOneShot(accesses: accesses) { [changes] in
                changes.yield()
            }
            let isEnded = state.withLock { state in
                if !state.isEnded { state.pending = pending }
                return state.isEnded
            }
            if isEnded { pending.end() }
        }

        func follow(_ changes: AsyncStream<Void>) async {
            for await _ in changes {
                guard let isolation else { return end() }
                await run(isolation: isolation)
            }
        }

        @usableFromInline func end() {
            let pending = state.withLock { state in
                state.isEnded = true
                return state.pending.take()
            }
            pending?.end()
        }
    }
#endif
