#if SwiftSyntax
    internal import Synchronization

    extension Observer.Tracking {

        final class Pending: Sendable {

            // swift-linter:disable:next lock without reason
            // REASON: the first didSet, on any thread and in synchronous code, reads the subscriptions to end
            // them while tracking may still append; the lock is held only to append or read the array.
            private let state: Mutex<[(Observer.Registrar.Extent, Observer.Subscription.ID)]>

            init() {
                self.state = Mutex([])
            }
        }
    }

    extension Observer.Tracking.Pending {

        var subscriptions: [(Observer.Registrar.Extent, Observer.Subscription.ID)] {
            state.withLock { $0 }
        }

        func append(_ extent: Observer.Registrar.Extent, _ id: Observer.Subscription.ID) {
            state.withLock { $0.append((extent, id)) }
        }
    }
#endif
