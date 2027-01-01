#if SwiftSyntax
    import Dispatch
    import Foundation
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    @testable import Observer

    @Observer::Observable
    private final class Assigned {
        var text: String
        var count = 0
        var rest: Int

        init(text: String) {
            self.count = 1
            self.text = text
            self.rest = 2
        }
    }

    @Observer::Observable
    private final class Observed {
        var count = 0 {
            didSet { seen.append(oldValue) }
        }
        var seen: [Int] = []
        var shadowed = 0 {
            didSet {
                let shadowed = "another value"
                seen.append(shadowed.count)
            }
        }
        var clamped = 0 {
            didSet { clamped = min(clamped, 10) }
        }
        var list: [Int] = [] {
            didSet { if self.list.count > 2 { self.list.removeFirst() } }
        }
    }

    private protocol Delegate: AnyObject {}

    private final class Recipient: Delegate {}

    private struct Item {}

    @Observer::Observable
    private final class Modified {
        weak var delegate: (any Delegate)?
        private var items: [Item] = []
        public private(set) var total = 0
        var flag = false

        var itemCount: Int { items.count }

        func raise() { total += 1 }
    }

    @Observer::Observable
    private final class Comparable: Equatable, Hashable, Codable {
        var value = 0

        static func == (lhs: Comparable, rhs: Comparable) -> Bool { lhs.value == rhs.value }

        func hash(into hasher: inout Hasher) { hasher.combine(value) }
    }

    @Observer::Observable
    private class Base {
        var base = 0
    }

    @Observer::Observable
    private final class Derived: Base {
        var derived = 0
    }

    private protocol Tag {}

    @Observer::Observable
    private final class Tagging: Observer::Observable & Tag {
        var value = 0
    }

    @Observer::Observable
    private final class Declared {
        var value = 0
    }

    extension Declared: Observer::Observable {}

    @Observer::Observable
    private struct Unique<T: ~Copyable>: ~Copyable {
        var count = 0
    }

    private struct Token: ~Copyable {
        var value = 0
    }

    @Observer::Observable
    private struct Holder: ~Copyable {
        @ObservationNoncopyable var token: Token = Token()
    }

    @Observer::Observable
    private final class Conditional {
        #if true
            var first = 0
            var second = 0
        #endif
        var third = 0
    }

    @Observer::Observable
    private final class Named {
        static let kind = "kind"
        static var name: String { "name" }
        var id = 0
        var name = ""
        var `default`: Int = 0
    }

    @Observer::Observable
    private final class Numbers {
        var values: [Int] = [1, 2, 3]
        var count = 0
    }

    private struct Failure: Swift.Error {}

    private final class Sentinel: Sendable {}

    enum `Observer.Tracking Subject Tests` {}

    extension `Observer.Tracking Subject Tests` {
        @Suite(.hang) struct `Every shape of subject is tracked` {}

        @Suite(.hang) struct `No change is missed and nothing is kept` {}
    }

    extension `Observer.Tracking Subject Tests`.`Every shape of subject is tracked` {

        private func changes(_ read: () -> Void, after write: () -> Void) -> Int {
            let fired = Atomic(0)
            Observer.Tracking.run(read, onChange: { fired.add(1, ordering: .relaxed) })
            write()
            return fired.load(ordering: .relaxed)
        }

        @Test
        func `an initializer assigns a tracked property`() {
            let subject = Assigned(text: "a")
            #expect(subject.text == "a")
            #expect(subject.count == 1)
            #expect(changes({ _ = subject.text }, after: { subject.text = "b" }) == 1)
        }

        @Test
        func `a property with observers keeps them and is tracked`() {
            let subject = Observed()
            #expect(changes({ _ = subject.count }, after: { subject.count = 4 }) == 1)
            #expect(subject.seen == [0])
            #expect(changes({ _ = subject.count }, after: { subject.count += 1 }) == 1)
            #expect(subject.seen == [0, 4])
        }

        @Test
        func `an observer that assigns its own property does not run again`() {
            let subject = Observed()
            #expect(changes({ _ = subject.clamped }, after: { subject.clamped = 50 }) == 1)
            #expect(subject.clamped == 10)
            subject.clamped += 100
            #expect(subject.clamped == 10)
            subject.shadowed = 1
            #expect(subject.seen.last == 13)
            subject.list = [1, 2, 3]
            subject.list.append(4)
            #expect(subject.list == [3, 4])
        }

        @Test
        func `the storage keeps the modifiers of the property`() {
            let subject = Modified()
            do {
                let recipient = Recipient()
                subject.delegate = recipient
                #expect(subject.delegate != nil)
            }
            #expect(subject.delegate == nil)
            #expect(subject.itemCount == 0)
            #expect(changes({ _ = subject.total }, after: { subject.raise() }) == 1)
            #expect(changes({ _ = subject.flag }, after: { subject.flag = true }) == 1)
        }

        @Test
        func `the registrar is no part of the value of its subject`() throws {
            #expect(Comparable() == Comparable())
            let encoded = try JSONEncoder().encode(Comparable())
            #expect(try JSONDecoder().decode(Comparable.self, from: encoded) == Comparable())
            #expect(Observer.Registrar() == Observer.Registrar())
            #expect(Observer.Registrar().hashValue == Observer.Registrar().hashValue)
        }

        @Test
        func `a subclass of an observable class is tracked in both`() {
            let subject = Derived()
            #expect(changes({ _ = subject.base }, after: { subject.base = 1 }) == 1)
            #expect(changes({ _ = subject.derived }, after: { subject.derived = 1 }) == 1)
        }

        @Test
        func `a conformance written by hand is not declared twice`() {
            func accept(_ value: some Observer::Observable) {}
            accept(Tagging())
            accept(Declared())
        }

        @Test
        func `a generic parameter may stay noncopyable`() {
            func accept<T: Observer::Observable & ~Copyable>(_ value: borrowing T) {}
            let subject = Unique<Token>()
            accept(subject)
        }

        @Test
        func `a noncopyable property is tracked`() {
            var subject = Holder()
            let fired = Atomic(0)
            Observer.Tracking.run {
                _ = subject.token.value
            } onChange: {
                fired.add(1, ordering: .relaxed)
            }
            subject.token.value = 1
            #expect(subject.token.value == 1)
            #expect(fired.load(ordering: .relaxed) == 1)
        }

        @Test
        func `properties inside a conditional block have their own numbers`() {
            let subject = Conditional()
            #expect(changes({ _ = subject.first }, after: { subject.second = 1 }) == 0)
            #expect(changes({ _ = subject.first }, after: { subject.third = 1 }) == 0)
            #expect(changes({ _ = subject.second }, after: { subject.second = 2 }) == 1)
        }

        @Test
        func `a static member takes no number and a keyword can name a property`() {
            let subject = Named()
            #expect(changes({ _ = subject.id }, after: { subject.name = "a" }) == 0)
            #expect(changes({ _ = subject.name }, after: { subject.default = 1 }) == 0)
            #expect(changes({ _ = subject.default }, after: { subject.default = 2 }) == 1)
        }
    }

    extension `Observer.Tracking Subject Tests`.`No change is missed and nothing is kept` {

        @Test
        func `a modification that throws is reported`() {
            let subject = Numbers()
            let fired = Atomic(0)
            Observer.Tracking.run {
                _ = subject.count
            } onChange: {
                fired.add(1, ordering: .relaxed)
            }
            func bump(_ value: inout Int) throws {
                value += 1
                throw Failure()
            }
            #expect(throws: Failure.self) { try bump(&subject.count) }
            #expect(fired.load(ordering: .relaxed) == 1)
        }

        @Test
        func `a modification inside apply is a read, and tells of the next write only`() {
            let subject = Numbers()
            let fired = Atomic(0)
            Observer.Tracking.run {
                subject.count += 1
                _ = subject.values.popLast()
            } onChange: {
                fired.add(1, ordering: .relaxed)
            }
            #expect(fired.load(ordering: .relaxed) == 0)
            subject.values.append(4)
            #expect(fired.load(ordering: .relaxed) == 1)
        }

        @Test
        func `a write of its own inside a nested tracking is not told to either`() {
            let subject = Numbers()
            let fired = Atomic(0)
            Observer.Tracking.run {
                _ = subject.count
                Observer.Tracking.run {
                    subject.count += 1
                } onChange: {
                    fired.add(1, ordering: .relaxed)
                }
            } onChange: {
                fired.add(1, ordering: .relaxed)
            }
            #expect(fired.load(ordering: .relaxed) == 0)
            subject.count = 9
            #expect(fired.load(ordering: .relaxed) == 2)
        }

        @Test
        func `a write from elsewhere between the read and the subscription is reported`() async {
            let registrar = Observer.Registrar()
            let fired = Atomic(0)
            let read = DispatchSemaphore(value: 0)
            let written = DispatchSemaphore(value: 0)
            let writer = Thread {
                read.wait()
                registrar.mutate(of: .init(0)) {}
                written.signal()
            }
            writer.start()
            Observer.Tracking.run {
                Observer.Tracking.access(registrar, .init(0))
                read.signal()
                written.wait()
            } onChange: {
                fired.add(1, ordering: .relaxed)
            }
            #expect(fired.load(ordering: .relaxed) == 1)
        }

        @Test
        func `a subject that ends inside apply leaves nothing behind`() {
            weak var released: Sentinel?
            do {
                let sentinel = Sentinel()
                released = sentinel
                Observer.Tracking.run {
                    _ = Declared().value
                } onChange: {
                    withExtendedLifetime(sentinel) {}
                }
            }
            #expect(released == nil)
        }

        @Test
        func `a subscription offered after the shot is not kept`() {
            let pending = Observer.Tracking.Pending()
            let registrar = Observer.Registrar()
            pending.append(registrar._extent, registrar.subscribe(to: [.init(0)]))
            #expect(pending.fire().count == 1)
            let late = registrar.subscribe(to: [.init(1)])
            pending.append(registrar._extent, late)
            #expect(pending.fire().isEmpty)
            #expect(registrar._extent.state.withLock { $0.observers[late] == nil && $0.observers.count == 1 })
        }
    }
#endif
