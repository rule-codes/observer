import Synchronization
import Tagged
import Testing

@testable import Observer

enum `Observer.Registrar Tests` {}

extension `Observer.Registrar Tests` {
    @Suite
    struct `Registrars manage property subscriptions` {}
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions` {
    @Suite struct `Subscriptions can be added and removed` {}

    @Suite struct `Notifications precede mutation` {}

    @Suite struct `Notifications follow mutation` {}

    @Suite struct `Mutations preserve effects and results` {}

    @Suite struct `Copies share registrar identity` {}

    @Suite struct `Noncopyable subjects publish mutations` {}
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Subscriptions can be added and removed` {

    @Test
    func `Subscribing returns distinct identifiers`() {
        let registrar = Observer.Registrar()
        let id1 = registrar.subscribe(to: [.init(0)])
        let id2 = registrar.subscribe(to: [.init(0)])
        let id3 = registrar.subscribe(to: [.init(1)])
        #expect(id1 != id2)
        #expect(id2 != id3)
        #expect(id1 != id3)
    }

    @Test
    func `One subscription can observe multiple properties`() {
        let registrar = Observer.Registrar()
        // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
        let firedFor = Mutex<Set<UInt32>>([])
        let id = registrar.subscribe(
            to: [.init(0), .init(1), .init(2)],
            willSet: { propertyID in
                firedFor.withLock { _ = $0.insert(propertyID.underlying) }
            }
        )
        registrar.willSet(.init(0))
        registrar.willSet(.init(1))
        registrar.willSet(.init(2))
        #expect(firedFor.withLock({ $0 }) == [0, 1, 2])
        registrar.unsubscribe(id)
    }

    @Test
    func `Unsubscribing removes the registration`() {
        let registrar = Observer.Registrar()
        let fireCount = Atomic(0)
        let id = registrar.subscribe(
            to: [.init(0)],
            didSet: { _ in fireCount.add(1, ordering: .relaxed) }
        )
        registrar.didSet(.init(0))
        #expect(fireCount.load(ordering: .relaxed) == 1)
        registrar.unsubscribe(id)
        registrar.didSet(.init(0))
        #expect(fireCount.load(ordering: .relaxed) == 1)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Notifications precede mutation` {

    @Test
    func `Matching properties receive notifications before mutation`() {
        let registrar = Observer.Registrar()
        let fired = Atomic(false)
        let id = registrar.subscribe(
            to: [.init(0)],
            willSet: { _ in fired.store(true, ordering: .relaxed) }
        )
        registrar.willSet(.init(0))
        #expect(fired.load(ordering: .relaxed) == true)
        registrar.unsubscribe(id)
    }

    @Test
    func `Unrelated properties do not receive notifications`() {
        let registrar = Observer.Registrar()
        let fired = Atomic(false)
        let id = registrar.subscribe(
            to: [.init(0)],
            willSet: { _ in fired.store(true, ordering: .relaxed) }
        )
        registrar.willSet(.init(1))
        #expect(fired.load(ordering: .relaxed) == false)
        registrar.unsubscribe(id)
    }

    @Test
    func `Mutation notifications preserve their phase order`() {
        let registrar = Observer.Registrar()
        // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
        let order = Mutex<[String]>([])
        let id = registrar.subscribe(
            to: [.init(0)],
            willSet: { _ in order.withLock { $0.append("will") } },
            didSet: { _ in order.withLock { $0.append("did") } }
        )
        registrar.willSet(.init(0))
        registrar.didSet(.init(0))
        #expect(order.withLock({ $0 }) == ["will", "did"])
        registrar.unsubscribe(id)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Notifications follow mutation` {

    @Test
    func `Matching properties receive notifications after mutation`() {
        let registrar = Observer.Registrar()
        // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
        let captured = Mutex<UInt32?>(nil)
        let id = registrar.subscribe(
            to: [.init(42)],
            didSet: { propertyID in captured.withLock { $0 = propertyID.underlying } }
        )
        registrar.didSet(.init(42))
        #expect(captured.withLock({ $0 }) == 42)
        registrar.unsubscribe(id)
    }

    @Test
    func `Every matching subscriber receives the notification`() {
        let registrar = Observer.Registrar()
        let aFired = Atomic(false)
        let bFired = Atomic(false)
        let idA = registrar.subscribe(
            to: [.init(0)],
            didSet: { _ in aFired.store(true, ordering: .relaxed) }
        )
        let idB = registrar.subscribe(
            to: [.init(0)],
            didSet: { _ in bFired.store(true, ordering: .relaxed) }
        )
        registrar.didSet(.init(0))
        #expect(aFired.load(ordering: .relaxed) == true)
        #expect(bFired.load(ordering: .relaxed) == true)
        registrar.unsubscribe(idA)
        registrar.unsubscribe(idB)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Mutations preserve effects and results` {

    @Test
    func `Mutation bodies run between the notification phases`() {
        let registrar = Observer.Registrar()
        // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
        let order = Mutex<[String]>([])
        let id = registrar.subscribe(
            to: [.init(0)],
            willSet: { _ in order.withLock { $0.append("will") } },
            didSet: { _ in order.withLock { $0.append("did") } }
        )
        let result = registrar.mutate(of: .init(0)) {
            order.withLock { $0.append("body") }
            return 42
        }
        #expect(result == 42)
        #expect(order.withLock({ $0 }) == ["will", "body", "did"])
        registrar.unsubscribe(id)
    }

    @Test
    func `Mutation failures preserve their type and finish notifications`() {
        let registrar = Observer.Registrar()
        enum Failure: Swift::Error, Equatable { case stopped }
        // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
        let order = Mutex<[String]>([])
        let id = registrar.subscribe(
            to: [.init(0)],
            willSet: { _ in order.withLock { $0.append("will") } },
            didSet: { _ in order.withLock { $0.append("did") } }
        )

        do throws(Failure) {
            try registrar.mutate(of: .init(0)) { () throws(Failure) in
                order.withLock { $0.append("body") }
                throw .stopped
            }
            Issue.record("Expected the mutation failure")
        } catch {
            #expect(error == .stopped)
        }
        #expect(order.withLock({ $0 }) == ["will", "body", "did"])
        registrar.unsubscribe(id)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Copies share registrar identity` {

    @Test
    func `Registrar copies share subscriptions and identity`() {
        let r1 = Observer.Registrar()
        let r2 = r1
        #expect(r1.id == r2.id)
        let fired = Atomic(false)
        let id = r1.subscribe(
            to: [.init(0)],
            didSet: { _ in fired.store(true, ordering: .relaxed) }
        )

        r2.didSet(.init(0))
        #expect(fired.load(ordering: .relaxed) == true)
        r2.unsubscribe(id)
        fired.store(false, ordering: .relaxed)
        r1.didSet(.init(0))
        #expect(fired.load(ordering: .relaxed) == false)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Noncopyable subjects publish mutations`.Counter {
    var raw: Int {
        _read {
            yield _raw
        }
        _modify {
            _$registrar.willSet(.init(0))
            yield &_raw
            _$registrar.didSet(.init(0))
        }
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Noncopyable subjects publish mutations` {

    struct Counter: ~Copyable, Observable {
        let _$registrar: Observer.Registrar
        var _raw: Int

        init() {
            self._$registrar = Observer.Registrar()
            self._raw = 0
        }
    }

    @Test
    func `Noncopyable subjects can publish observed assignments`() {
        var counter = `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Noncopyable subjects publish mutations`.Counter()
        let fired = Atomic(false)
        let id = counter._$registrar.subscribe(
            to: [.init(0)],
            didSet: { _ in fired.store(true, ordering: .relaxed) }
        )

        counter.raw = 42
        #expect(counter.raw == 42)
        #expect(fired.load(ordering: .relaxed) == true)

        counter._$registrar.unsubscribe(id)
    }

    @Test
    func `Noncopyable subjects publish changes through mutable accessors`() {
        var counter = `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Noncopyable subjects publish mutations`.Counter()
        let fireCount = Atomic(0)
        let id = counter._$registrar.subscribe(
            to: [.init(0)],
            didSet: { _ in fireCount.add(1, ordering: .relaxed) }
        )

        counter.raw += 1
        counter.raw += 1
        counter.raw += 1
        #expect(counter.raw == 3)
        #expect(fireCount.load(ordering: .relaxed) == 3)

        counter._$registrar.unsubscribe(id)
    }
}

extension `Observer.Registrar Tests`.`Registrars manage property subscriptions`.`Subscriptions can be added and removed` {
    final class Sentinel: Sendable {}

    @Test
    func `A subscription stays until the last copy of its registrar goes away, and is then released without being called`() {
        weak var released: Sentinel?
        let calls = Atomic(0)
        do {
            let sentinel = Sentinel()
            released = sentinel
            let first = Observer.Registrar()
            do {
                let copy = first
                _ = copy.subscribe(
                    to: [.init(0)],
                    willSet: { _ in withExtendedLifetime(sentinel) { _ = calls.add(1, ordering: .relaxed) } },
                    didSet: { _ in withExtendedLifetime(sentinel) { _ = calls.add(1, ordering: .relaxed) } }
                )
            }
            first.mutate(of: .init(0)) {}
            #expect(calls.load(ordering: .relaxed) == 2)
        }
        #expect(released == nil)
        #expect(calls.load(ordering: .relaxed) == 2)
    }
}
