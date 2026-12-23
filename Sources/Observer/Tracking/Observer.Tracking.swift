#if SwiftSyntax
    import _Concurrency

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
            let (result, accesses) = record(within: enclosing, apply)
            enclosing?.merge(accesses)
            guard !accesses.isEmpty else { return result }

            _installOneShot(accesses: accesses, onChange: onChange)

            return result
        }
    }

    extension Observer.Tracking {

        static func record<R>(within enclosing: Frame?, _ apply: () -> R) -> (result: R, accesses: Frame.Accesses) {
            let current = Frame(enclosing: enclosing)
            let result = $frame.withValue(current) { apply() }
            return (result, current.accesses)
        }
    }

    extension Observer.Tracking {

        @discardableResult
        static func _installOneShot(
            accesses: Frame.Accesses,
            onChange: @escaping @Sendable () -> Void
        ) -> Pending {

            let pending = Pending()

            let cleanup: @Sendable () -> Void = {
                pending.end()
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

            return pending
        }
    }
#endif
