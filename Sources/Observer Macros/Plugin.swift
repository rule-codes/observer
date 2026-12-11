#if SwiftSyntax
    import SwiftCompilerPlugin
    import SwiftSyntaxMacros

    @main
    struct Plugin: CompilerPlugin {
        let providingMacros: [Macro.Type] = [
            Ignored.self,
            Observable.self,
            Tracked.self,
        ]
    }
#else
    @main
    enum Plugin {}

    extension Plugin {
        static func main() {}
    }
#endif
