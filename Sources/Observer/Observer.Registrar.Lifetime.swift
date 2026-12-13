import Lock
import Tagged

extension Observer.Registrar {

    @usableFromInline final class Lifetime: Sendable {
        let extent: Extent

        init(_ extent: Extent) {
            self.extent = extent
        }

        deinit {
            let removed = extent.state.withLock { state -> [Observer.Subscription.ID: Registration] in
                let observers = state.observers
                state.observers = [:]
                state.lookups = [:]
                return observers
            }
            withExtendedLifetime(removed) {}
        }
    }
}
