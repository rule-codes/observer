#if SwiftSyntax
    import Synchronization
    import Testing

    @testable import Observer

    @Suite
    struct `Observer.Tracking.Loop Tests` {

        final class Subject: Sendable {
            let registrar = Observer.Registrar()
            // SAFETY: several tasks write the subject at once in synchronous setters, so an actor cannot hold its values.
            private let values = Mutex<[UInt32: Int]>([:])

            subscript(_ property: UInt32) -> Int {
                Observer.Tracking.access(registrar, .init(property))
                return values.withLock { $0[property, default: 0] }
            }

            func add(_ amount: Int = 1, to property: UInt32 = 0) {
                registrar.mutate(of: .init(property)) {
                    values.withLock { $0[property, default: 0] += amount }
                }
            }

            var subscriptions: Int {
                registrar._extent.state.withLock { $0.observers.count }
            }

            func isRead(_ property: UInt32) -> Bool {
                registrar._extent.state.withLock { $0.lookups[.init(property)] != nil }
            }
        }

        actor Reader {
            private var loop: Observer.Tracking.Loop?

            func keep(_ apply: @escaping @Sendable () -> Void) {
                loop = Observer.Tracking.Loop(isolation: self, apply)
            }

            func step(_ body: @Sendable (isolated Reader) -> Void) {
                body(self)
            }

            func runAgain() {
                loop?._core.run(isolation: self)
            }

            func cancel() {
                loop?.cancel()
            }

            func drop() {
                loop = nil
            }

            var task: Task<Void, Never>? {
                loop?._task
            }
        }

        @MainActor
        final class Holder {
            var loop: Observer.Tracking.Loop?
        }

        final class Sentinel: Sendable {
            private let report: AsyncStream<Int>.Continuation

            init(_ report: AsyncStream<Int>.Continuation) {
                self.report = report
            }

            deinit {
                report.finish()
            }
        }

        enum Mark {
            @TaskLocal static var value = 0
        }

        let subject = Subject()
        let reader = Reader()
        let seen: AsyncStream<Int>
        let report: AsyncStream<Int>.Continuation

        init() {
            (seen, report) = AsyncStream.makeStream()
        }
    }

    extension `Observer.Tracking.Loop Tests` {

        @Test
        func `it runs once at once and again after each change`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, report] in report.yield(subject[0]) }
            #expect(await runs.next() == 0)
            subject.add()
            #expect(await runs.next() == 1)
            subject.add()
            #expect(await runs.next() == 2)
        }

        @Test
        func `it tracks what the latest run read and nothing older`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, report] in
                let property = UInt32(subject[0])
                report.yield(subject[property + 1])
            }
            #expect(await runs.next() == 0)
            await reader.step { [subject] _ in
                #expect(subject.isRead(1))
                #expect(!subject.isRead(2))
            }
            subject.add()
            #expect(await runs.next() == 0)
            await reader.step { [subject] _ in
                #expect(!subject.isRead(1))
                #expect(subject.isRead(2))
            }
            subject.add(5, to: 1)
            subject.add(7, to: 2)
            #expect(await runs.next() == 7)
        }

        @Test
        func `cancel ends it and leaves no subscription`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, report] in report.yield(subject[0]) }
            #expect(await runs.next() == 0)
            #expect(subject.subscriptions == 1)
            await reader.cancel()
            #expect(subject.subscriptions == 0)
            subject.add()
            await reader.cancel()
            await reader.step { [report] _ in report.finish() }
            #expect(await runs.next() == nil)
        }

        @Test
        func `cancel ends the task that waits for the next change, while its token stays`() async throws {
            await reader.keep { [subject] in _ = subject[0] }
            let task = try #require(await reader.task)
            await reader.cancel()
            await task.value
            #expect(await reader.task != nil)
        }

        @Test
        func `a closure that reads nothing runs once and leaves no subscription`() async {
            let runs = Atomic(0)
            await reader.keep { runs.add(1, ordering: .relaxed) }
            #expect(runs.load(ordering: .relaxed) == 1)
            #expect(subject.subscriptions == 0)
        }

        @Test @MainActor
        func `a closure that cancels its own loop leaves no subscription for what it reads after that`() async {
            var runs = seen.makeAsyncIterator()
            let holder = Holder()
            holder.loop = Observer.Tracking.Loop { [subject, report] in
                holder.loop?.cancel()
                report.yield(subject[0])
            }
            #expect(await runs.next() == 0)
            #expect(subject.subscriptions == 1)
            subject.add()
            #expect(await runs.next() == 1)
            #expect(subject.subscriptions == 0)
            holder.loop = nil
        }

        @Test
        func `a change made before cancel in the same step gives no run after it`() async {
            let runs = Atomic(0)
            await reader.keep { [subject] in
                _ = subject[0]
                runs.add(1, ordering: .relaxed)
            }
            await reader.step { [subject] reader in
                subject.add()
                reader.cancel()
            }
            await reader.runAgain()
            #expect(runs.load(ordering: .relaxed) == 1)
            #expect(subject.subscriptions == 0)
        }

        @Test
        func `it ends when its token goes away, with no subscription and no closure left`() async {
            var runs = seen.makeAsyncIterator()
            do {
                let sentinel = Sentinel(report)
                await reader.keep { [subject] in withExtendedLifetime(sentinel) { _ = subject[0] } }
            }
            #expect(subject.subscriptions == 1)
            await reader.drop()
            #expect(subject.subscriptions == 0)
            #expect(await runs.next() == nil)
        }

        @Test
        func `an actor that keeps its own loop is released, and the loop with it`() async {
            var runs = seen.makeAsyncIterator()
            do {
                let owner = Reader()
                let sentinel = Sentinel(report)
                await owner.keep { [subject] in withExtendedLifetime(sentinel) { _ = subject[0] } }
                #expect(subject.subscriptions == 1)
            }
            #expect(await runs.next() == nil)
            #expect(subject.subscriptions == 0)
        }

        @Test
        func `a change made while the closure runs gives another run`() async {
            var runs = seen.makeAsyncIterator()
            let isFirst = Atomic(true)
            await reader.keep { [subject, report] in
                let value = subject[0]
                if isFirst.exchange(false, ordering: .relaxed) {
                    Observer.Tracking.$frame.withValue(nil) { subject.add() }
                }
                report.yield(value)
            }
            #expect(await runs.next() == 0)
            #expect(await runs.next() == 1)
        }

        @Test
        func `no change of several tasks at once is lost`() async {
            await reader.keep { [subject, report] in report.yield(subject[0] + subject[1]) }
            await withTaskGroup { group in
                for task in 0..<8 {
                    group.addTask { [subject] in
                        for _ in 0..<500 { subject.add(to: UInt32(task % 2)) }
                    }
                }
            }
            var runs = 0
            for await value in seen {
                runs += 1
                if value == 4_000 { break }
            }
            #expect(runs <= 4_001)
            await reader.cancel()
            #expect(subject.subscriptions == 0)
        }

        @Test
        func `several changes in one step give one further run`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, report] in report.yield(subject[0] + subject[1]) }
            #expect(await runs.next() == 0)
            await reader.step { [subject] _ in
                subject.add()
                subject.add(to: 1)
                subject.add()
            }
            #expect(await runs.next() == 3)
            await reader.step { [subject] _ in subject.add() }
            #expect(await runs.next() == 4)
        }

        @Test
        func `every run is on the actor the caller chose`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, reader, report] in
                reader.preconditionIsolated()
                report.yield(subject[0])
            }
            #expect(await runs.next() == 0)
            await Task { @concurrent [subject] in subject.add() }.value
            #expect(await runs.next() == 1)
        }

        @Test @MainActor
        func `a closure of the main actor runs there by default`() async {
            var runs = seen.makeAsyncIterator()
            var count = 0
            let loop = Observer.Tracking.Loop { [subject, report] in
                MainActor.preconditionIsolated()
                count += 1
                report.yield(subject[0])
            }
            #expect(count == 1)
            #expect(await runs.next() == 0)
            subject.add()
            #expect(count == 1)
            #expect(await runs.next() == 1)
            #expect(count == 2)
            loop.cancel()
        }

        @Test
        func `onChange is called after the write, before the write returns`() {
            let read = Atomic(0)
            Observer.Tracking.run {
                _ = subject[0]
            } onChange: { [subject] in
                read.store(subject[0], ordering: .relaxed)
            }
            subject.add()
            #expect(read.load(ordering: .relaxed) == 1)
        }

        @Test
        func `each run sees the task-local values of the place where the loop began`() async {
            var runs = seen.makeAsyncIterator()
            await Mark.$value.withValue(1) {
                await reader.keep { [subject, report] in
                    _ = subject[0]
                    report.yield(Mark.value)
                }
            }
            #expect(await runs.next() == 1)
            Mark.$value.withValue(2) { subject.add() }
            #expect(await runs.next() == 1)
        }

        @Test
        func `a tracking around it is not told of what the loop read`() async {
            await reader.step { [subject] reader in
                let isFired = Atomic(false)
                Observer.Tracking.run {
                    reader.keep { _ = subject[0] }
                } onChange: {
                    isFired.store(true, ordering: .relaxed)
                }
                #expect(subject.subscriptions == 1)
                subject.add()
                #expect(isFired.load(ordering: .relaxed) == false)
            }
        }

        @Test
        func `a closure that writes what it read does not run itself again`() async {
            var runs = seen.makeAsyncIterator()
            await reader.keep { [subject, report] in
                let value = subject[0]
                subject.add(10)
                report.yield(value)
            }
            #expect(await runs.next() == 0)
            subject.add()
            #expect(await runs.next() == 11)
        }
    }
#endif
