#if SwiftSyntax
    public import _Concurrency

    extension Observer.Tracking {

        @frozen public struct Loop: ~Copyable, Sendable {
            @usableFromInline let _core: Core
            @usableFromInline let _task: Task<Void, Never>

            public init(
                isolation: isolated any Actor = #isolation,
                _ apply: @escaping () -> Void
            ) {
                let (changes, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
                let core = Core(isolation: isolation, changes: continuation, apply)
                core.run(isolation: isolation, within: Observer.Tracking.frame)
                self._core = core
                self._task = Task { await core.follow(changes) }
            }

            deinit {
                _core.end()
                _task.cancel()
            }
        }
    }

    extension Observer.Tracking.Loop {

        public func cancel() {
            _core.end()
            _task.cancel()
        }
    }
#endif
