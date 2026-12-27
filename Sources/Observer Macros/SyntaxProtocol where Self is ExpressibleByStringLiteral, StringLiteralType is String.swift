#if SwiftSyntax
    import SwiftSyntax

    extension SyntaxProtocol where Self: ExpressibleByStringLiteral, StringLiteralType == String {
        init(parsing source: String) {
            self.init(stringLiteral: source)
        }
    }
#endif
