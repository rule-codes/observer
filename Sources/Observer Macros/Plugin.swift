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
    /// Without the trait no macro is built; the plugin still needs an entry point to link.
    @main
    enum Plugin {}

    extension Plugin {
        static func main() {}
    }
#endif
