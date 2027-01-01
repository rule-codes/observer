import Lock
import Standard_Library_Extensions_Test_Support
import Synchronization
import Testing

@testable import Observer

enum `Subscription Identity Tests` {}

extension `Subscription Identity Tests` {
    @Suite struct `Subscription identities are never reused` {
        @Test func `Retired identifiers never cancel later subscriptions`() {
            let registrar = Observer.Registrar()
            let calls = Atomic(0)
            let retired = registrar.subscribe(to: [.init(0)])
            registrar.unsubscribe(retired)
            let active = registrar.subscribe(
                to: [.init(0)],
                didSet: { _ in
                    calls.add(1, ordering: .relaxed)
                }
            )

            #expect(retired != active)
            registrar.unsubscribe(retired)
            registrar.unsubscribe(.init(UInt64.max))
            registrar.didSet(.init(0))
            #expect(calls.load(ordering: .relaxed) == 1)
            registrar.unsubscribe(active)
            #expect(registrar._extent.state.withLock { $0.observers.isEmpty && $0.lookups.isEmpty })
        }

        @Test func `Fresh registrars isolate identical property and subscription numbers`() {
            let first = Observer.Registrar()
            let second = Observer.Registrar()
            // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
            let calls = Mutex<[String]>([])
            let firstID = first.subscribe(
                to: [.init(0)],
                didSet: { _ in
                    calls.withLock { $0.append("first") }
                }
            )
            let secondID = second.subscribe(
                to: [.init(0)],
                didSet: { _ in
                    calls.withLock { $0.append("second") }
                }
            )

            #expect(first.id != second.id)
            #expect(firstID == secondID)
            first.didSet(.init(0))
            #expect(calls.withLock({ $0 }) == ["first"])
            first.unsubscribe(firstID)
            second.didSet(.init(0))
            #expect(calls.withLock({ $0 }) == ["first", "second"])
            second.unsubscribe(secondID)
        }

        @Test func `The final identifiers preserve existing registrations and property indexes`() {
            let registrar = Observer.Registrar()
            // SAFETY: a synchronous `@Sendable` callback writes it, so no actor can hold it, and no atomic holds this value.
            let calls = Mutex<[UInt32]>([])
            let first = registrar.subscribe(
                to: [.init(0)],
                didSet: { property in
                    calls.withLock { $0.append(property.underlying) }
                }
            )
            registrar._extent.state.withLock { $0.nextSubscriptionID = UInt64.max - 2 }

            let penultimate = registrar.subscribe(to: [.init(1)])
            let last = registrar.subscribe(
                to: [.init(2)],
                didSet: { property in
                    calls.withLock { $0.append(property.underlying) }
                }
            )

            #expect(first.underlying == 0)
            #expect(penultimate.underlying == UInt64.max - 2)
            #expect(last.underlying == UInt64.max - 1)
            registrar.didSet(.init(0))
            registrar.didSet(.init(2))
            #expect(calls.withLock({ $0 }) == [0, 2])
            registrar.unsubscribe(first)
            registrar.unsubscribe(penultimate)
            registrar.unsubscribe(last)
            #expect(registrar._extent.state.withLock { $0.observers.isEmpty && $0.lookups.isEmpty })
        }

        @Test(.hang) func `Exhaustion fails instead of recycling a retired subscription identifier`() async {
            await #expect(processExitsWith: .failure) {
                let registrar = Observer.Registrar()
                let first = registrar.subscribe(to: [.init(0)])
                registrar.unsubscribe(first)
                registrar._extent.state.withLock { $0.nextSubscriptionID = UInt64.max - 1 }
                let last = registrar.subscribe(to: [.init(1)])
                precondition(last.underlying == UInt64.max - 1)
                registrar.unsubscribe(last)
                _ = registrar.subscribe(to: [.init(2)])
            }
        }
    }
}
