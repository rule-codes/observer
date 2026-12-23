#if SwiftSyntax
    import SwiftDiagnostics

    extension Observable {
        struct Refusal {
            let message: String
        }
    }

    extension Observable.Refusal: DiagnosticMessage {
        var diagnosticID: MessageID { MessageID(domain: "Observer", id: "Observable") }

        var severity: DiagnosticSeverity { .error }
    }
#endif
