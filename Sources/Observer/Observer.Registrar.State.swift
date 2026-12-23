import Tagged

extension Observer.Registrar {

    @usableFromInline struct State: Sendable {

        var lookups: [Observer.Property.ID: Set<Observer.Subscription.ID>] = [:]

        var observers: [Observer.Subscription.ID: Registration] = [:]

        var nextSubscriptionID: UInt64? = 0

        #if SwiftSyntax
            var versions: [Observer.Property.ID: UInt64] = [:]
        #endif
    }
}
