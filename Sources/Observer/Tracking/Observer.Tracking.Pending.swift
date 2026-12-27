#if SwiftSyntax
    import Lock

    extension Observer.Tracking {

        final class Pending: Sendable {

            // SAFETY: the first didSet, on any thread and in synchronous code, ends the subscriptions while
            // tracking may still add one; the lock is held only to change or read the two values.
            private let state: Lock<(subscriptions: [(Observer.Registrar.Extent, Observer.Subscription.ID)], isFired: Bool)>

            init() {
                self.state = Lock((subscriptions: [], isFired: false))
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

        func end() {
            for (extent, id) in fire() {
                extent.unsubscribe(id)
            }
        }

        func append(_ extent: Observer.Registrar.Extent, _ id: Observer.Subscription.ID) {
            let isFired = state.withLock { state in
                if !state.isFired { state.subscriptions.append((extent, id)) }
                return state.isFired
            }
            if isFired { extent.unsubscribe(id) }
        }
    }
#endif
