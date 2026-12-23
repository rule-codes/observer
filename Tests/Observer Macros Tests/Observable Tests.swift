#if SwiftSyntax
    import SwiftSyntax
    import SwiftSyntaxMacroExpansion
    import SwiftSyntaxMacros
    import SwiftSyntaxMacrosGenericTestSupport
    import Testing

    @testable import Observer_Macros

    private let testMacros: [String: MacroSpec] = [
        "Observable": MacroSpec(type: Observable.self, conformances: [TypeSyntax(IdentifierTypeSyntax(name: .identifier("Observable")))]),
        "_ObservationTracked": MacroSpec(type: Tracked.self),
        "ObservationIgnored": MacroSpec(type: Ignored.self),
    ]

    private func expectMacroExpansion(
        _ originalSource: String,
        expandedSource: String,
        diagnostics: [DiagnosticSpec] = [],
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) {
        assertMacroExpansion(
            originalSource,
            expandedSource: expandedSource,
            diagnostics: diagnostics,
            macroSpecs: testMacros,
            failureHandler: { failure in
                Issue.record(
                    Comment(rawValue: failure.message),
                    sourceLocation: SourceLocation(
                        fileID: failure.location.fileID.description,
                        filePath: failure.location.filePath.description,
                        line: Int(failure.location.line),
                        column: Int(failure.location.column)
                    )
                )
            },
            fileID: fileID,
            filePath: filePath,
            line: line,
            column: column
        )
    }

    enum `Observable Tests` {}

    extension `Observable Tests` {
        @Suite
        struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Observable Tests`.Test.Unit {

        @Test
        func `a class with two stored vars expands to target shape`() {
            expectMacroExpansion(
                """
                @Observable
                final class Counter {
                    var x: Int = 0
                    var y: Int = 0
                }
                """,
                expandedSource: """
                    final class Counter {
                        var x: Int {
                            @storageRestrictions(initializes: _x)
                            init(initialValue) {
                                _x = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _x
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _x = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_x
                            }
                        }

                        private var _x: Int
                        var y: Int {
                            @storageRestrictions(initializes: _y)
                            init(initialValue) {
                                _y = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(1))
                                yield _y
                            }
                            set {
                                _$registrar.willSet(.init(1))
                                _y = newValue
                                _$registrar.didSet(.init(1))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(1))
                                _$registrar.willSet(.init(1))
                                defer {
                                    _$registrar.didSet(.init(1))
                                }
                                yield &_y
                            }
                        }

                        private var _y: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Counter: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `noncopyable struct expansion composes with ~Copyable Self`() {

            expectMacroExpansion(
                """
                @Observable
                struct Foo: ~Copyable {
                    var x: Int = 0
                }
                """,
                expandedSource: """
                    struct Foo: ~Copyable {
                        var x: Int {
                            @storageRestrictions(initializes: _x)
                            init(initialValue) {
                                _x = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _x
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _x = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_x
                            }
                        }

                        private var _x: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Foo: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `class subject synthesizes accessors and conformance`() {
            expectMacroExpansion(
                """
                @Observable
                class Box {
                    var value: Int = 0
                }
                """,
                expandedSource: """
                    class Box {
                        var value: Int {
                            @storageRestrictions(initializes: _value)
                            init(initialValue) {
                                _value = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _value
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _value = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_value
                            }
                        }

                        private var _value: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Box: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `a property without a type annotation keeps its initializer on the storage peer`() {
            expectMacroExpansion(
                """
                @Observable
                class Box {
                    var value = 0
                }
                """,
                expandedSource: """
                    class Box {
                        var value {
                            @storageRestrictions(initializes: _value)
                            init(initialValue) {
                                _value = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _value
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _value = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_value
                            }
                        }

                        private var _value = 0

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Box: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `generic struct preserves the type parameter in the storage peer`() {
            expectMacroExpansion(
                """
                @Observable
                struct Box<T>: ~Copyable {
                    var value: T
                }
                """,
                expandedSource: """
                    struct Box<T>: ~Copyable {
                        var value: T {
                            @storageRestrictions(initializes: _value)
                            init(initialValue) {
                                _value = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _value
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _value = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_value
                            }
                        }

                        private var _value: T

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Box: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }
    }

    extension `Observable Tests`.Test.`Edge Case` {

        @Test
        func `mixed let and var only tracks var`() {
            expectMacroExpansion(
                """
                @Observable
                final class Counter {
                    let id: Int
                    var x: Int = 0
                }
                """,
                expandedSource: """
                    final class Counter {
                        let id: Int
                        var x: Int {
                            @storageRestrictions(initializes: _x)
                            init(initialValue) {
                                _x = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _x
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _x = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_x
                            }
                        }

                        private var _x: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Counter: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `an ignored var gets no accessor and no position`() {
            expectMacroExpansion(
                """
                @Observable
                final class Model {
                    var a: Int = 0
                    @ObservationIgnored var cache: Int = 0
                    var b: Int = 0
                }
                """,
                expandedSource: """
                    final class Model {
                        var a: Int {
                            @storageRestrictions(initializes: _a)
                            init(initialValue) {
                                _a = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _a
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _a = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_a
                            }
                        }

                        private var _a: Int
                        var cache: Int = 0
                        var b: Int {
                            @storageRestrictions(initializes: _b)
                            init(initialValue) {
                                _b = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(1))
                                yield _b
                            }
                            set {
                                _$registrar.willSet(.init(1))
                                _b = newValue
                                _$registrar.didSet(.init(1))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(1))
                                _$registrar.willSet(.init(1))
                                defer {
                                    _$registrar.didSet(.init(1))
                                }
                                yield &_b
                            }
                        }

                        private var _b: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Model: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }

        @Test
        func `underscore-prefixed var is not tracked`() {
            expectMacroExpansion(
                """
                @Observable
                final class Counter {
                    var _internal: Int = 0
                    var x: Int = 0
                }
                """,
                expandedSource: """
                    final class Counter {
                        var _internal: Int = 0
                        var x: Int {
                            @storageRestrictions(initializes: _x)
                            init(initialValue) {
                                _x = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield _x
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                _x = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield &_x
                            }
                        }

                        private var _x: Int

                        private let _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()
                    }

                    extension Counter: Observer::Observer.`Protocol` {
                    }
                    """
            )
        }
    }
#endif

#if SwiftSyntax
    extension `Observable Tests`.Test.`Edge Case` {

        @Test
        func `a copyable struct is refused`() {
            expectMacroExpansion(
                """
                @Observable
                struct Counter {
                    var x: Int = 0
                }
                """,
                expandedSource: """
                    struct Counter {
                        var x: Int = 0
                    }
                    """,
                diagnostics: [
                    DiagnosticSpec(
                        message:
                            "@Observable needs a class or a '~Copyable' struct: copies of a struct would share one registrar",
                        line: 1,
                        column: 1
                    )
                ]
            )
        }

        @Test
        func `the storage keeps every modifier and attribute but the access`() {
            expectMacroExpansion(
                """
                final class Box {
                    @available(*, deprecated) @_ObservationTracked public private(set) nonisolated(unsafe) var x: Int = 0
                }
                """,
                expandedSource: """
                    final class Box {
                        @available(*, deprecated) public private(set) nonisolated(unsafe) var x: Int {
                            @storageRestrictions(initializes: _x)
                            init(initialValue) {
                                unsafe _x = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                yield unsafe _x
                            }
                            set {
                                _$registrar.willSet(.init(0))
                                unsafe _x = newValue
                                _$registrar.didSet(.init(0))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(0))
                                _$registrar.willSet(.init(0))
                                defer {
                                    _$registrar.didSet(.init(0))
                                }
                                yield unsafe &_x
                            }
                        }

                        @available(*, deprecated) nonisolated(unsafe) private var _x: Int
                    }
                    """
            )
        }

        @Test
        func `the property number 0x1F is read as 31`() {
            expectMacroExpansion(
                """
                final class Box {
                    @_ObservationTracked(0x1F) var value: Int
                }
                """,
                expandedSource: """
                    final class Box {
                        var value: Int {
                            @storageRestrictions(initializes: _value)
                            init(initialValue) {
                                _value = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(31))
                                yield _value
                            }
                            set {
                                _$registrar.willSet(.init(31))
                                _value = newValue
                                _$registrar.didSet(.init(31))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(31))
                                _$registrar.willSet(.init(31))
                                defer {
                                    _$registrar.didSet(.init(31))
                                }
                                yield &_value
                            }
                        }

                        private var _value: Int
                    }
                    """
            )
        }

        @Test
        func `the property number 0b1_1 is read as 3`() {
            expectMacroExpansion(
                """
                final class Box {
                    @_ObservationTracked(0b1_1) var value: Int
                }
                """,
                expandedSource: """
                    final class Box {
                        var value: Int {
                            @storageRestrictions(initializes: _value)
                            init(initialValue) {
                                _value = initialValue
                            }
                            _read {
                                Observer::Observer.Tracking.access(_$registrar, .init(3))
                                yield _value
                            }
                            set {
                                _$registrar.willSet(.init(3))
                                _value = newValue
                                _$registrar.didSet(.init(3))
                            }
                            _modify {
                                Observer::Observer.Tracking.access(_$registrar, .init(3))
                                _$registrar.willSet(.init(3))
                                defer {
                                    _$registrar.didSet(.init(3))
                                }
                                yield &_value
                            }
                        }

                        private var _value: Int
                    }
                    """
            )
        }

        @Test
        func `an argument that is no number of a property is refused`() {
            expectMacroExpansion(
                """
                final class Box {
                    @_ObservationTracked(number) var value: Int
                }
                """,
                expandedSource: """
                    final class Box {
                        var value: Int

                        private var _value: Int
                    }
                    """,
                diagnostics: [
                    DiagnosticSpec(
                        message: "the property number must be an integer literal that fits UInt32",
                        line: 2,
                        column: 5
                    )
                ]
            )
        }
    }
#endif
