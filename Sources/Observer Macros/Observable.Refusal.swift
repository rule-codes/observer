#if SwiftSyntax
    import SwiftDiagnostics
    import SwiftSyntax
    import SwiftSyntaxMacros

    extension Observable {
        struct Refusal {
            let message: String
        }
    }

    extension Observable.Refusal: DiagnosticMessage {
        var diagnosticID: MessageID { MessageID(domain: "Observer", id: "Observable") }

        var severity: DiagnosticSeverity { .error }
    }

    extension Observable.Refusal {
        func report(at node: AttributeSyntax, in context: some MacroExpansionContext) {
            context.diagnose(Diagnostic(node: node, message: self))
        }
    }
#endif
