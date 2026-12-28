// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "raster",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [
        .library(name: "Raster", targets: ["Raster"]),
        .library(name: "Raster CoreGraphics", targets: ["Raster CoreGraphics"]),
        .library(name: "Raster Pixel", targets: ["Raster Pixel"]),
    ],
    traits: [
        .trait(
            name: "CoreGraphics",
            description: "Raster CoreGraphics: a raster of BGRA pixels as a CoreGraphics image, and back, on Apple platforms",
            enabledTraits: ["Pixel"]
        ),
        .trait(name: "Pixel", description: "Raster Pixel: rows of bytes read as a raster of swift-pixel's BGRA pixels, and back"),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-codes/angle", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/direction", branch: "main"),
        .package(url: "https://github.com/rule-codes/exponential", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/geometry",
            branch: "main",
            traits: [.trait(name: "Affine")]
        ),
        .package(url: "https://github.com/rule-codes/matrix", branch: "main"),
        .package(url: "https://github.com/rule-codes/numeric", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/pixel", branch: "main"),
        .package(url: "https://github.com/rule-codes/point", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
    ],
    targets: [
        .target(
            name: "Raster",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Direction", package: "direction"),
                .product(name: "Exponential", package: "exponential"),
                .product(name: "Geometry", package: "geometry"),
                .product(name: "Matrix", package: "matrix"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Point", package: "point"),
            ]
        ),
        .target(
            name: "Raster Pixel",
            dependencies: [
                .product(name: "Standard Library Extensions Span", package: "standard-library-extensions"),
                .target(name: "Raster"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Pixel", package: "pixel"),
            ]
        ),
        .target(
            name: "Raster CoreGraphics",
            dependencies: [
                .target(name: "Raster"),
                .target(name: "Raster Pixel"),
            ]
        ),
        .testTarget(
            name: "Raster Tests",
            dependencies: [
                .target(name: "Raster"),
                .product(name: "Angle", package: "angle"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Random", package: "random"),
            ]
        ),
        .testTarget(
            name: "Raster Pixel Tests",
            dependencies: [
                .target(name: "Raster Pixel")
            ]
        ),
        .testTarget(
            name: "Raster CoreGraphics Tests",
            dependencies: [
                .target(name: "Raster CoreGraphics")
            ]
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
