#if SwiftSyntax
    @attached(peer)
    public macro ObservationNoncopyable() =
        #externalMacro(
            module: "Observer_Macros",
            type: "Ignored"
        )
#endif
