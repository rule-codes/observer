public import Lock
import Tagged

extension Observer.Registrar {

    @usableFromInline final class Extent: Sendable {
        // SAFETY: willSet and didSet run in synchronous setters on any thread, so an actor cannot hold the
        // subscriptions; the lock is held only to change or read them, never while a callback runs. It is `Lock`
        // and not `Mutex` because Observer builds on Embedded.
        @usableFromInline let state: Lock<State>

        init() {
            self.state = Lock(State())
        }
    }
}

extension Observer.Registrar.Extent {

    func subscribe(
        to properties: Set<Observer.Property.ID>,
        willSet: (@Sendable (Observer.Property.ID) -> Void)? = nil,
        didSet: (@Sendable (Observer.Property.ID) -> Void)? = nil
    ) -> Observer.Subscription.ID {
        self.state.withLock { state in
            guard let rawValue = state.nextSubscriptionID else {
                preconditionFailure()
            }
            let id = Observer.Subscription.ID(rawValue)
            state.nextSubscriptionID = rawValue == UInt64.max ? nil : rawValue + 1

            state.observers[id] = Observer.Registrar.Registration(
                properties: properties,
                willSet: willSet,
                didSet: didSet
            )

            for propertyID in properties {
                state.lookups[propertyID, default: []].insert(id)
            }

            return id
        }
    }

    #if SwiftSyntax
        func version(of propertyID: Observer.Property.ID) -> UInt64 {
            self.state.withLock { state in
                if let version = state.versions[propertyID] { return version }
                state.versions[propertyID] = 0
                return 0
            }
        }

        func changed(since versions: [Observer.Property.ID: UInt64]) -> Bool {
            self.state.withLock { state in
                versions.contains { state.versions[$0.key] != $0.value }
            }
        }
    #endif

    func unsubscribe(_ subscriptionID: Observer.Subscription.ID) {
        let removed = self.state.withLock { state -> Observer.Registrar.Registration? in
            guard let observer = state.observers.removeValue(forKey: subscriptionID) else {
                return nil
            }
            for propertyID in observer.properties {
                state.lookups[propertyID]?.remove(subscriptionID)
                if state.lookups[propertyID]?.isEmpty == true {
                    state.lookups[propertyID] = nil
                }
            }
            return observer
        }
        withExtendedLifetime(removed) {}
    }
}
