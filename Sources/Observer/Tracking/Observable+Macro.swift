#if SwiftSyntax
    @attached(member, names: named(_$registrar))
    @attached(extension, conformances: Observable)
    @attached(memberAttribute)
    public macro Observable() =
        #externalMacro(
            module: "Observer_Macros",
            type: "Observable"
        )
#endif
