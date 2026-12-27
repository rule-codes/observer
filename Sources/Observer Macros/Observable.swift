#if SwiftSyntax
    import SwiftSyntax
    import SwiftSyntaxMacros

    @frozen public struct Observable {}

    extension VariableDeclSyntax {

        fileprivate var isObservableStored: Bool {
            guard bindingSpecifier.tokenKind == .keyword(.var) else { return false }
            for modifier in modifiers {
                switch modifier.name.tokenKind {
                case .keyword(.static), .keyword(.class), .keyword(.lazy):
                    return false

                default:
                    continue
                }
            }
            if isIgnored { return false }
            for binding in bindings {
                if binding.isComputed { return false }
                if let id = binding.pattern.as(IdentifierPatternSyntax.self),
                    id.identifier.bare.hasPrefix("_")
                {
                    return false
                }
            }
            return true
        }

        fileprivate var isIgnored: Bool {
            carries("ObservationIgnored")
        }

        var bindingNames: [String] {
            bindings.compactMap { $0.pattern.as(IdentifierPatternSyntax.self)?.identifier.bare }
        }

        func carries(_ macro: String) -> Bool {
            attributes.contains { $0.as(AttributeSyntax.self)?.names(macro) ?? false }
        }
    }

    extension AttributeSyntax {
        func names(_ macro: String) -> Bool {
            let name = attributeName.trimmedDescription
            return name == macro || name.hasSuffix(".\(macro)") || name.hasSuffix("::\(macro)")
        }
    }

    extension PatternBindingSyntax {
        fileprivate var isComputed: Bool {
            guard let block = accessorBlock else { return false }
            guard case .accessors(let accessors) = block.accessors else { return true }
            return accessors.contains { accessor in
                switch accessor.accessorSpecifier.tokenKind {
                case .keyword(.willSet), .keyword(.didSet):
                    return false

                default:
                    return true
                }
            }
        }
    }

    extension TokenSyntax {
        var bare: String {
            let text = text
            guard text.count > 2, text.first == "`", text.last == "`" else { return text }
            return String(text.dropFirst().dropLast())
        }
    }

    extension MemberBlockItemListSyntax {
        fileprivate var observableNames: [String] {
            var names: [String] = []
            for item in self {
                if let variable = item.decl.as(VariableDeclSyntax.self) {
                    if variable.isObservableStored { names.append(contentsOf: variable.bindingNames) }
                } else if let conditional = item.decl.as(IfConfigDeclSyntax.self) {
                    for clause in conditional.clauses {
                        if case .decls(let members) = clause.elements {
                            names.append(contentsOf: members.observableNames)
                        }
                    }
                }
            }
            var seen: Set<String> = []
            return names.filter { seen.insert($0).inserted }
        }
    }

    extension DeclGroupSyntax {
        fileprivate var isCopyableStruct: Bool {
            guard let structure = self.as(StructDeclSyntax.self) else { return false }
            let inherited = structure.inheritanceClause?.inheritedTypes.map(\.type) ?? []
            return !inherited.flatMap(\.composed).contains { $0.suppressed == "Copyable" }
        }
    }

    extension DeclGroupSyntax {
        fileprivate var isDecodable: Bool {
            let inherited = inheritanceClause?.inheritedTypes.map(\.type) ?? []
            return inherited.flatMap(\.composed).contains { type in
                ["Codable", "Decodable", "Swift.Codable", "Swift.Decodable"].contains(type.trimmedDescription)
            }
        }
    }

    extension TypeSyntax {
        fileprivate var composed: [TypeSyntax] {
            self.as(CompositionTypeSyntax.self)?.elements.map(\.type) ?? [self]
        }

        fileprivate var suppressed: String? {
            guard let suppression = self.as(SuppressedTypeSyntax.self) else { return nil }
            let name = suppression.type.trimmedDescription
            return String(name.split(whereSeparator: { $0 == "." || $0 == ":" }).last ?? "")
        }
    }

    extension Observable: MemberMacro {
        public static func expansion(
            of node: AttributeSyntax,
            providingMembersOf declaration: some DeclGroupSyntax,
            conformingTo protocols: [TypeSyntax],
            in context: some MacroExpansionContext
        ) throws(Never) -> [DeclSyntax] {

            _ = protocols

            if declaration.isCopyableStruct {
                Refusal(
                    message: "@Observable needs a class or a '~Copyable' struct: copies of a struct would share one registrar"
                ).report(at: node, in: context)
                return []
            }
            for member in declaration.memberBlock.members {
                if let varDecl = member.decl.as(VariableDeclSyntax.self),
                    varDecl.bindingNames.contains("_$registrar")
                {
                    return []
                }
            }
            let specifier = declaration.isDecodable ? "var" : "let"
            return [
                DeclSyntax(
                    parsing:
                        "private \(specifier) _$registrar: Observer::Observer.Registrar = Observer::Observer.Registrar()"
                )
            ]
        }
    }

    extension Observable: ExtensionMacro {
        public static func expansion(
            of node: AttributeSyntax,
            attachedTo declaration: some DeclGroupSyntax,
            providingExtensionsOf type: some TypeSyntaxProtocol,
            conformingTo protocols: [TypeSyntax],
            in context: some MacroExpansionContext
        ) throws(Never) -> [ExtensionDeclSyntax] {
            guard !protocols.isEmpty, !declaration.isCopyableStruct else { return [] }
            var suppressions: [ConformanceRequirementSyntax] = []
            for enclosing in context.lexicalContext.reversed() {
                suppressions.append(contentsOf: suppressedRequirements(of: enclosing))
            }
            suppressions.append(contentsOf: suppressedRequirements(of: Syntax(declaration)))
            let clause = GenericWhereClauseSyntax {
                for suppression in suppressions {
                    GenericRequirementSyntax(requirement: .conformanceRequirement(suppression))
                }
            }
            return [
                ExtensionDeclSyntax(
                    extendedType: type.trimmed,
                    inheritanceClause: InheritanceClauseSyntax {
                        InheritedTypeSyntax(type: TypeSyntax(parsing: "Observer::Observer.`Protocol`"))
                    },
                    genericWhereClause: suppressions.isEmpty ? nil : clause
                ) {}
            ]
        }

        private static func suppressedRequirements(of declaration: Syntax) -> [ConformanceRequirementSyntax] {
            let parameters: GenericParameterClauseSyntax?
            let requirements: GenericWhereClauseSyntax?
            if let structure = declaration.as(StructDeclSyntax.self) {
                parameters = structure.genericParameterClause
                requirements = structure.genericWhereClause
            } else if let type = declaration.as(ClassDeclSyntax.self) {
                parameters = type.genericParameterClause
                requirements = type.genericWhereClause
            } else if let enumeration = declaration.as(EnumDeclSyntax.self) {
                parameters = enumeration.genericParameterClause
                requirements = enumeration.genericWhereClause
            } else {
                return []
            }
            var result: [ConformanceRequirementSyntax] = []
            for parameter in parameters?.parameters ?? [] {
                for type in parameter.inheritedType?.composed ?? [] where type.suppressed != nil {
                    let name = IdentifierTypeSyntax(name: parameter.name.trimmed)
                    result.append(ConformanceRequirementSyntax(leftType: name, rightType: type.trimmed))
                }
            }
            for requirement in requirements?.requirements ?? [] {
                guard let conformance = requirement.requirement.as(ConformanceRequirementSyntax.self) else {
                    continue
                }
                let left = conformance.leftType.trimmed
                for type in conformance.rightType.composed where type.suppressed != nil {
                    result.append(ConformanceRequirementSyntax(leftType: left, rightType: type.trimmed))
                }
            }
            return result
        }
    }

    extension Observable {
        static func tracked(_ index: Int) -> AttributeSyntax {
            AttributeSyntax(parsing: "@_ObservationTracked(\(index))")
        }
    }

    extension Observable: MemberAttributeMacro {
        public static func expansion(
            of node: AttributeSyntax,
            attachedTo declaration: some DeclGroupSyntax,
            providingAttributesFor member: some DeclSyntaxProtocol,
            in context: some MacroExpansionContext
        ) throws(Never) -> [AttributeSyntax] {
            guard !declaration.isCopyableStruct,
                let varDecl = member.as(VariableDeclSyntax.self),
                varDecl.isObservableStored,
                let varName = varDecl.bindingNames.first,
                !varDecl.carries("_ObservationTracked"),
                let index = declaration.memberBlock.members.observableNames.firstIndex(of: varName)
            else {
                return []
            }
            return [tracked(index)]
        }
    }
#endif
