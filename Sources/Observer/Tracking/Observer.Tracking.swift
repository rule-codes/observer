#if SwiftSyntax
    import _Concurrency
    internal import Synchronization

    extension Observer {

        @frozen public enum Tracking {}
    }

    extension Observer.Tracking {

        public static func access(
            _ registrar: Observer.Registrar,
            _ propertyID: Observer.Property.ID
        ) {
            guard let frame else { return }
            frame.record(registrar, propertyID)
        }
    }

    extension Observer.Tracking {

        @TaskLocal static var frame: Frame?
    }

    extension Observer.Tracking {

        public static func run<R>(
            _ apply: () -> R,
            onChange: @escaping @Sendable () -> Void
        ) -> R {
            let enclosing = frame
            let current = Frame(enclosing: enclosing)
            let result = $frame.withValue(current) { apply() }

            let accesses = current.accesses
            enclosing?.merge(accesses)
            guard !accesses.isEmpty else { return result }

            _installOneShot(accesses: accesses, onChange: onChange)

            return result
        }
    }

    extension Observer.Tracking {

        @discardableResult
        static func _installOneShot(
            accesses: Frame.Accesses,
            onChange: @escaping @Sendable () -> Void
        ) -> Ownership.Latch<@Sendable () -> Void> {

            let pending = Pending()

            let cleanup: @Sendable () -> Void = {
                for (extent, id) in pending.fire() {
                    extent.unsubscribe(id)
                }
                onChange()
            }

            let latch = Ownership.Latch<@Sendable () -> Void>(cleanup)

            for (_, value) in accesses {
                let extent = value.registrar._extent
                let id = extent.subscribe(
                    to: Set(value.versions.keys),
                    didSet: { @Sendable [latch] _ in
                        latch.take()?()
                    }
                )
                guard pending.append(extent, id) else {
                    extent.unsubscribe(id)
                    break
                }
                if extent.changed(since: value.versions) {
                    latch.take()?()
                    break
                }
            }

            return latch
        }
    }
#endif
