public import Tagged

extension Observer {

    @frozen public enum Subscription {}
}

extension Observer.Subscription {

    public typealias ID = Tagged<Observer.Subscription, UInt64>
}
