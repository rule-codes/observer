# observer

Use this package when you hand-write an observable subject, of any kind, including ~Copyable and ~Escapable ones, and need a thread-safe registry that delivers will-set and did-set notifications per property to subscribers.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/observer", branch: "main")`
- `.product(name: "Observer", package: "observer")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Observer` (library)

## Traits

- `SwiftSyntax`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Observer

- `Observable` (protocol)
- `Observable()` (macro)
- `ObservationIgnored()` (macro)
- `ObservationNoncopyable()` (macro)
- `Observer` (enum)
- `Observer.Property` (enum)
- `Observer.Property.ID` (typealias)
- `Observer.Protocol` (typealias)
- `Observer.Registrar` (struct)
- `Observer.Subscription` (enum)
- `Observer.Subscription.ID` (typealias)
- `Observer.Subscription.Token` (struct)
- `Observer.Tracking` (enum)
- `Observer.Tracking.Loop` (struct)

### Observer_Macros

- `Ignored` (struct)
- `Observable` (struct)
- `Tracked` (struct)
