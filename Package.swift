// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "observer",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Observer", targets: ["Observer"]),
        .library(name: "Observer Test Support", targets: ["Observer Test Support"]),
    ],
    traits: [
        .trait(name: "SwiftSyntax", description: "Observer.Tracking.run and the @Observable macro")
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(
            url: "https://github.com/rule-codes/tagged",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/ownership",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
    ],
    targets: [
        .target(
            name: "Observer",
            dependencies: [
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Lock", package: "lock"),
                .target(name: "Observer Macros", condition: .when(traits: ["SwiftSyntax"])),
            ],
            path: "Sources/Observer"
        ),
        .macro(
            name: "Observer Macros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(name: "SwiftDiagnostics", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
            ],
            path: "Sources/Observer Macros"
        ),
        .target(
            name: "Observer Test Support",
            dependencies: [
                .target(name: "Observer")
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Observer Tests",
            dependencies: [
                .target(name: "Observer"),
                .target(name: "Observer Test Support"),
                .product(name: "Lock", package: "lock"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ],
            path: "Tests/Observer Tests"
        ),
        .testTarget(
            name: "Observer Macros Tests",
            dependencies: [
                .target(name: "Observer Macros"),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax", condition: .when(traits: ["SwiftSyntax"])),
                .product(
                    name: "SwiftSyntaxMacrosGenericTestSupport",
                    package: "swift-syntax",
                    condition: .when(traits: ["SwiftSyntax"])
                ),
            ],
            path: "Tests/Observer Macros Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
