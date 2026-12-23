#if SwiftSyntax
    import Testing

    @testable import Observer

    private enum Observer {}

    @Observable
    private final class Shadowed {
        var value = 0
    }

    @Suite struct `Observer.Tracking Shadowed Tests` {
        @Test func `a type of the same name does not reach the generated code`() {
            #expect(Shadowed().value == 0)
        }
    }
#endif
