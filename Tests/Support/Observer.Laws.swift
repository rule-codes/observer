#if SwiftSyntax
    public import Observer
    import Synchronization

    extension Observer {
        public enum Laws {}
    }

    extension Observer.Laws {
        public static func change<Subject: Observable>(
            of subject: Subject,
            reading: (Subject) -> Void,
            writing: (Subject) -> Void
        ) -> Bool {
            let changes = Atomic<Int>(0)
            Observer.Tracking.run {
                reading(subject)
            } onChange: {
                changes.add(1, ordering: .sequentiallyConsistent)
            }
            let before = changes.load(ordering: .sequentiallyConsistent)
            writing(subject)
            return before == 0 && changes.load(ordering: .sequentiallyConsistent) == 1
        }
    }
#endif
