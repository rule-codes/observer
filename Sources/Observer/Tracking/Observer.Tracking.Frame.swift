#if SwiftSyntax
    internal import Synchronization

    extension Observer.Tracking {

        final class Frame: Sendable {

            let enclosing: Frame?

            // SAFETY: a tracked getter records its access from synchronous code on whatever thread reads it, so
            // an actor cannot take the record; the lock is held only to change the dictionary.
            private let state: Mutex<Accesses>

            init(enclosing: Frame? = nil) {
                self.enclosing = enclosing
                self.state = Mutex([:])
            }
        }
    }

    extension Observer.Tracking.Frame {

        typealias Accesses = [ObjectIdentifier: (
            registrar: Observer.Registrar, versions: [Observer.Property.ID: UInt64]
        )]
    }

    extension Observer.Tracking.Frame {

        var accesses: Accesses {
            state.withLock { $0 }
        }

        func record(_ registrar: Observer.Registrar, _ propertyID: Observer.Property.ID) {
            let key = registrar.id
            guard state.withLock({ $0[key]?.versions[propertyID] == nil }) else { return }
            let version = registrar._extent.version(of: propertyID)
            merge([key: (registrar, [propertyID: version])])
        }

        func wrote(_ key: ObjectIdentifier, _ propertyID: Observer.Property.ID) {
            state.withLock { accesses in
                if let version = accesses[key]?.versions[propertyID] {
                    accesses[key]?.versions[propertyID] = version &+ 1
                }
            }
            enclosing?.wrote(key, propertyID)
        }

        func merge(_ other: Accesses) {
            state.withLock { accesses in
                for (key, value) in other {
                    if var existing = accesses[key] {
                        existing.versions.merge(value.versions) { first, _ in first }
                        accesses[key] = existing
                    } else {
                        accesses[key] = value
                    }
                }
            }
        }
    }
#endif
