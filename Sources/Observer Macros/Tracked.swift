#if SwiftSyntax
    import SwiftDiagnostics
    import SwiftSyntax
    import SwiftSyntaxMacros

    @frozen public struct Tracked {}

    extension VariableDeclSyntax {

        fileprivate var trackedBinding: PatternBindingSyntax? {
            guard bindings.count == 1, let binding = bindings.first,
                binding.pattern.is(IdentifierPatternSyntax.self),
                binding.typeAnnotation != nil || binding.initializer != nil
            else { return nil }
            return binding
        }

        fileprivate var storageName: TokenSyntax? {
            guard let identifier = trackedBinding?.pattern.as(IdentifierPatternSyntax.self) else { return nil }
            let name = "_\(identifier.identifier.bare)"
            let isPlain = name.allSatisfy { $0 == "_" || $0.isLetter || $0.isNumber }
            return .identifier(isPlain ? name : "`\(name)`")
        }

        fileprivate func storage(named name: TokenSyntax) -> VariableDeclSyntax? {
            guard var binding = trackedBinding else { return nil }
            binding.pattern = PatternSyntax(IdentifierPatternSyntax(identifier: name))
            if binding.typeAnnotation != nil { binding.initializer = nil }
            if let observers = binding.accessorBlock,
                let written = trackedBinding?.pattern.as(IdentifierPatternSyntax.self)?.identifier.bare,
                !observers.tokens(viewMode: .sourceAccurate).contains(where: { token in
                    let before = token.previousToken(viewMode: .sourceAccurate)?.tokenKind
                    return token.bare == written && (before == .keyword(.let) || before == .keyword(.var))
                })
            {
                binding.accessorBlock = Tracked.Redirection(from: written, to: name)
                    .rewrite(observers)
                    .cast(AccessorBlockSyntax.self)
            }

            var copy = trimmed
            copy.attributes = attributes.filter { element in
                guard let attribute = element.as(AttributeSyntax.self) else { return true }
                return !["_ObservationTracked", "ObservationIgnored", "ObservationNoncopyable"]
                    .contains { attribute.names($0) }
            }
            var kept = modifiers.filter { modifier in
                switch modifier.name.tokenKind {
                case .keyword(.open), .keyword(.public), .keyword(.package), .keyword(.internal),
                    .keyword(.fileprivate), .keyword(.private):
                    return false

                default:
                    return true
                }
            }.map { $0.trimmed.with(\.trailingTrivia, .space) }
            kept.append(DeclModifierSyntax(name: .keyword(.private, trailingTrivia: .space)))
            copy.modifiers = DeclModifierListSyntax(kept)
            copy.bindingSpecifier = .keyword(.var, trailingTrivia: .space)
            copy.bindings = PatternBindingListSyntax([binding.trimmed])
            return copy
        }
    }

    extension Tracked {
        static func id(from node: AttributeSyntax) -> UInt32? {
            guard let arguments = node.arguments?.as(LabeledExprListSyntax.self),
                let first = arguments.first
            else { return 0 }
            guard let literal = first.expression.as(IntegerLiteralExprSyntax.self),
                let value = literal.representedLiteralValue
            else { return nil }
            return UInt32(exactly: value)
        }

        static func initializer(of storage: TokenSyntax, marked unsafe: String) -> AccessorDeclSyntax {
            """
            @storageRestrictions(initializes: \(storage))
            init(initialValue) {
                \(raw: unsafe)\(storage) = initialValue
            }
            """
        }
    }

    extension Tracked: AccessorMacro {
        public static func expansion(
            of node: AttributeSyntax,
            providingAccessorsOf declaration: some DeclSyntaxProtocol,
            in context: some MacroExpansionContext
        ) throws(Never) -> [AccessorDeclSyntax] {
            guard let varDecl = declaration.as(VariableDeclSyntax.self),
                let storage = varDecl.storageName
            else {
                return []
            }
            guard let id = id(from: node) else {
                context.diagnose(
                    Diagnostic(
                        node: Syntax(node),
                        message: Observable.Refusal(
                            message: "the property number must be an integer literal that fits UInt32"
                        )
                    )
                )
                return []
            }

            let isUnsafe = varDecl.modifiers.contains { $0.detail?.detail.text == "unsafe" }
            let unsafe = isUnsafe ? "unsafe " : ""
            let initAcc = initializer(of: storage, marked: unsafe)

            let readAcc: AccessorDeclSyntax = """
                _read {
                    Observer::Observer.Tracking.access(_$registrar, .init(\(raw: id)))
                    yield \(raw: unsafe)\(storage)
                }
                """
            let setAcc: AccessorDeclSyntax = """
                set {
                    _$registrar.willSet(.init(\(raw: id)))
                    \(raw: unsafe)\(storage) = newValue
                    _$registrar.didSet(.init(\(raw: id)))
                }
                """
            let modifyAcc: AccessorDeclSyntax = """
                _modify {
                    Observer::Observer.Tracking.access(_$registrar, .init(\(raw: id)))
                    _$registrar.willSet(.init(\(raw: id)))
                    defer { _$registrar.didSet(.init(\(raw: id))) }
                    yield \(raw: unsafe)&\(storage)
                }
                """
            if varDecl.carries("ObservationNoncopyable") {
                return [initAcc, readAcc, modifyAcc]
            }
            return [initAcc, readAcc, setAcc, modifyAcc]
        }
    }

    extension Tracked: PeerMacro {
        public static func expansion(
            of node: AttributeSyntax,
            providingPeersOf declaration: some DeclSyntaxProtocol,
            in context: some MacroExpansionContext
        ) throws(Never) -> [DeclSyntax] {
            guard let varDecl = declaration.as(VariableDeclSyntax.self),
                let name = varDecl.storageName,
                let storage = varDecl.storage(named: name)
            else {
                return []
            }
            return [DeclSyntax(storage)]
        }
    }
#endif
