#if SwiftSyntax
    internal import Synchronization

    extension Observer.Tracking {

        final class Pending: Sendable {

            // SAFETY: the first didSet, on any thread and in synchronous code, ends the subscriptions while
            // tracking may still add one; the lock is held only to change or read the two values.
            private let state: Mutex<(subscriptions: [(Observer.Registrar.Extent, Observer.Subscription.ID)], isFired: Bool)>

            init() {
                self.state = Mutex((subscriptions: [], isFired: false))
            }
        }
    }

    extension Observer.Tracking.Pending {

        func fire() -> [(Observer.Registrar.Extent, Observer.Subscription.ID)] {
            state.withLock { state in
                state.isFired = true
                let subscriptions = state.subscriptions
                state.subscriptions = []
                return subscriptions
            }
        }

        func append(_ extent: Observer.Registrar.Extent, _ id: Observer.Subscription.ID) -> Bool {
            state.withLock { state in
                guard !state.isFired else { return false }
                state.subscriptions.append((extent, id))
                return true
            }
        }
    }
#endif
