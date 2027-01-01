import Standard_Library_Extensions_Test_Support
import Synchronization
import Testing

@testable import Observer

extension `Observer.Registrar Tests` {
    @Suite(.bug("https://github.com/rule-codes/Issues/issues/444"))
    struct `Registrar callbacks permit reentrancy` {
        final class Capture: Sendable {
            let registrar: Observer.Registrar
            let onRelease: @Sendable () -> Void

            init(_ registrar: Observer.Registrar, onRelease: @escaping @Sendable () -> Void) {
                self.registrar = registrar
                self.onRelease = onRelease
            }

            deinit {
                let id = registrar.subscribe(to: [.init(1)])
                registrar.unsubscribe(id)
                onRelease()
            }
        }

        static func installCapture(
            on registrar: Observer.Registrar,
            onRelease: @escaping @Sendable () -> Void
        ) -> Observer.Subscription.ID {
            let capture = `Observer.Registrar Tests`.`Registrar callbacks permit reentrancy`.Capture(registrar, onRelease: onRelease)
            return registrar.subscribe(
                to: [.init(0)],
                didSet: { [capture] _ in
                    withExtendedLifetime(capture) {}
                }
            )
        }

        @Test(.hang) func `Unsubscribing releases callback captures after unlocking`() async {
            await #expect(processExitsWith: .success) {
                let watchdog = Task.detached {
                    try await Task.sleep(for: .seconds(5))
                    preconditionFailure("Registrar destructor reentrancy timed out")
                }
                defer { watchdog.cancel() }

                let registrar = Observer.Registrar()
                let releases = Atomic(0)
                let id = `Observer.Registrar Tests`.`Registrar callbacks permit reentrancy`.installCapture(on: registrar) { releases.add(1, ordering: .relaxed) }

                registrar.unsubscribe(id)

                precondition(releases.load(ordering: .relaxed) == 1)
            }
        }

        @Test(.hang) func `Unsubscribing during dispatch preserves the captured callback snapshot`() async {
            await #expect(processExitsWith: .success) {
                let watchdog = Task.detached {
                    try await Task.sleep(for: .seconds(5))
                    preconditionFailure("Registrar callback reentrancy timed out")
                }
                defer { watchdog.cancel() }

                let registrar = Observer.Registrar()
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let ids = Mutex<[Observer.Subscription.ID]>([])
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let calls = Mutex<[Int]>([])
                for index in (0..<2) {
                    let id = registrar.subscribe(
                        to: [.init(0)],
                        didSet: { _ in
                            for id in ids.withLock({ $0 }) { registrar.unsubscribe(id) }
                            calls.withLock { $0.append(index) }
                        }
                    )
                    ids.withLock { $0.append(id) }
                }

                registrar.didSet(.init(0))
                precondition(calls.withLock({ $0 }).sorted() == [0, 1])
                registrar.didSet(.init(0))
                precondition(calls.withLock({ $0 }).count == 2)
            }
        }

        @Test(.hang) func `Subscriptions added during dispatch begin with the next snapshot`() async {
            await #expect(processExitsWith: .success) {
                let watchdog = Task.detached {
                    try await Task.sleep(for: .seconds(5))
                    preconditionFailure("Registrar subscription reentrancy timed out")
                }
                defer { watchdog.cancel() }

                let registrar = Observer.Registrar()
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let added = Mutex<Observer.Subscription.ID?>(nil)
                let calls = Atomic(0)
                let first = registrar.subscribe(
                    to: [.init(0)],
                    didSet: { _ in
                        if added.withLock({ $0 }) == nil {
                            let id = registrar.subscribe(
                                to: [.init(0)],
                                didSet: { _ in
                                    calls.add(1, ordering: .relaxed)
                                }
                            )
                            added.withLock { $0 = id }
                        }
                    }
                )

                registrar.didSet(.init(0))
                precondition(calls.load(ordering: .relaxed) == 0)
                registrar.didSet(.init(0))
                precondition(calls.load(ordering: .relaxed) == 1)
                registrar.unsubscribe(first)
                if let id = added.withLock({ $0 }) { registrar.unsubscribe(id) }
            }
        }

        @Test(.hang) func `Notification phases capture subscriptions independently`() async {
            await #expect(processExitsWith: .success) {
                let watchdog = Task.detached {
                    try await Task.sleep(for: .seconds(5))
                    preconditionFailure("Registrar phase reentrancy timed out")
                }
                defer { watchdog.cancel() }

                let registrar = Observer.Registrar()
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let original = Mutex<Observer.Subscription.ID?>(nil)
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let replacement = Mutex<Observer.Subscription.ID?>(nil)
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let events = Mutex<[String]>([])
                let id = registrar.subscribe(
                    to: [.init(0)],
                    willSet: { _ in
                        events.withLock { $0.append("will") }
                        registrar.unsubscribe(original.withLock({ $0 })!)
                        let added = registrar.subscribe(
                            to: [.init(0)],
                            didSet: { _ in
                                events.withLock { $0.append("replacement did") }
                            }
                        )
                        replacement.withLock { $0 = added }
                    },
                    didSet: { _ in events.withLock { $0.append("original did") } }
                )
                original.withLock { $0 = id }

                registrar.mutate(of: .init(0)) {
                    events.withLock { $0.append("body") }
                }

                precondition(events.withLock({ $0 }) == ["will", "body", "replacement did"])
                if let id = replacement.withLock({ $0 }) { registrar.unsubscribe(id) }
            }
        }

        struct Result: ~Copyable { let value: Int }

        @Test(.hang) func `Mutation bodies can reenter the registrar and return noncopyable results`() async {
            await #expect(processExitsWith: .success) {
                let watchdog = Task.detached {
                    try await Task.sleep(for: .seconds(5))
                    preconditionFailure("Registrar mutation reentrancy timed out")
                }
                defer { watchdog.cancel() }

                let registrar = Observer.Registrar()
                // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
                let events = Mutex<[String]>([])
                let id = registrar.subscribe(
                    to: [.init(0)],
                    willSet: { _ in events.withLock { $0.append("will") } },
                    didSet: { _ in events.withLock { $0.append("did") } }
                )

                let result = registrar.mutate(of: .init(0)) {
                    let transient = registrar.subscribe(to: [.init(1)])
                    registrar.unsubscribe(transient)
                    events.withLock { $0.append("body") }
                    return `Observer.Registrar Tests`.`Registrar callbacks permit reentrancy`.Result(value: 42)
                }

                precondition(result.value == 42)
                precondition(events.withLock({ $0 }) == ["will", "body", "did"])
                registrar.unsubscribe(id)
            }
        }
    }
}
