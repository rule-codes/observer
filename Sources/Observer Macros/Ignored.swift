#if SwiftSyntax
    import SwiftSyntax
    import SwiftSyntaxMacros

    @frozen public struct Ignored {}

    extension Ignored: PeerMacro {
        public static func expansion(
            of node: AttributeSyntax,
            providingPeersOf declaration: some DeclSyntaxProtocol,
            in context: some MacroExpansionContext
        ) throws(Never) -> [DeclSyntax] {
            []
        }
    }
#endif
