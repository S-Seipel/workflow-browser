// swift-tools-version: 5.9
import PackageDescription

#if os(macOS)
let externalDependencies: [Package.Dependency] = [
    .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.11.0")
]
let browserDependencies: [Target.Dependency] = [
    "WorkflowsCore",
    .product(name: "Sparkle", package: "Sparkle")
]
#else
// The portable core remains testable without downloading macOS binary frameworks.
let externalDependencies: [Package.Dependency] = []
let browserDependencies: [Target.Dependency] = ["WorkflowsCore"]
#endif

let package = Package(
    name: "WorkflowsBrowser",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WorkflowsCore", targets: ["WorkflowsCore"]),
        .executable(name: "WorkflowsBrowser", targets: ["WorkflowsBrowser"])
    ],
    dependencies: externalDependencies,
    targets: [
        .target(name: "WorkflowsCore"),
        .executableTarget(
            name: "WorkflowsBrowser",
            dependencies: browserDependencies,
            resources: [.process("Resources")],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"], .when(platforms: [.macOS]))
            ]
        ),
        .testTarget(name: "WorkflowsCoreTests", dependencies: ["WorkflowsCore"])
    ],
    swiftLanguageVersions: [.v5]
)
