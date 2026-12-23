#if !hasFeature(Embedded)
    extension Observer.Registrar: Codable {
        public init(from decoder: any Decoder) throws {
            self.init()
        }

        public func encode(to encoder: any Encoder) throws {
            _ = encoder.singleValueContainer()
        }
    }
#endif
