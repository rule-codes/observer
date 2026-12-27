#if SwiftSyntax
    import SwiftSyntax

    extension Tracked {
        final class Redirection: SyntaxRewriter {
            let name: String
            let storage: TokenSyntax

            init(from name: String, to storage: TokenSyntax) {
                self.name = name
                self.storage = storage
                super.init()
            }

            private func redirected(_ node: DeclReferenceExprSyntax) -> DeclReferenceExprSyntax {
                guard node.baseName.bare == name else { return node }
                var copy = node
                copy.baseName = storage.with(\.leadingTrivia, node.baseName.leadingTrivia)
                    .with(\.trailingTrivia, node.baseName.trailingTrivia)
                return copy
            }

            override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
                ExprSyntax(redirected(node))
            }

            override func visit(_ node: MemberAccessExprSyntax) -> ExprSyntax {
                var copy = node
                if node.base?.as(DeclReferenceExprSyntax.self)?.baseName.tokenKind == .keyword(.self) {
                    copy.declName = redirected(node.declName)
                } else if let base = node.base {
                    copy.base = visit(base)
                }
                return ExprSyntax(copy)
            }

            override func visit(_ node: KeyPathPropertyComponentSyntax) -> KeyPathPropertyComponentSyntax {
                node
            }
        }
    }
#endif
