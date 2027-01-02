#if SwiftSyntax
    import Observer
    import Observer_Test_Support
    import Testing

    @Observable
    private final class Subject {
        var read: Int = 0
        var other: Int = 0
    }

    @Suite
    struct `Observer.Laws Tests` {
        @Test
        func `a write to a property that was read under tracking reports once`() {
            #expect(
                Observer.Laws.change(of: Subject()) {
                    _ = $0.read
                } writing: {
                    $0.read += 1
                }
            )
        }

        @Test
        func `a write to a property that was not read reports nothing`() {
            #expect(
                !Observer.Laws.change(of: Subject()) {
                    _ = $0.read
                } writing: {
                    $0.other += 1
                }
            )
        }
    }
#endif
