extension Observer.Registrar: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool { true }
}

extension Observer.Registrar: Hashable {
    public func hash(into hasher: inout Hasher) {}
}
