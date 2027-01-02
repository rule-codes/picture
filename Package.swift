// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "picture",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [
        .library(name: "Picture", targets: ["Picture"]),
        .library(name: "Picture CPU", targets: ["Picture CPU"]),
        .library(name: "Picture Coder", targets: ["Picture Coder"]),
        .library(name: "Picture Drawing", targets: ["Picture Drawing"]),
        .library(name: "Picture Dependency", targets: ["Picture Dependency"]),
        .library(name: "Picture Metal", targets: ["Picture Metal"]),
        .library(name: "Picture WebGPU", targets: ["Picture WebGPU"]),
        .library(name: "Picture PNG", targets: ["Picture PNG"]),
        .library(name: "Picture ISO 18004", targets: ["Picture ISO 18004"]),
        .library(name: "Picture Store", targets: ["Picture Store"]),
        .library(name: "Picture Test Support", targets: ["Picture Test Support"]),
    ],
    traits: [
        .trait(name: "CPU", description: "Picture CPU: the renderer in pure Swift"),
        .trait(name: "Coder", description: "Picture Coder: a picture's canonical byte form, written and read back"),
        .trait(
            name: "Drawing",
            description: "Picture Drawing: drawing as a contract, answered in pure Swift or on the GPU by whoever owns what is kept",
            enabledTraits: ["CPU"]
        ),
        .trait(
            name: "Metal",
            description: "Picture Metal: the renderer on the GPU through Metal, on Apple platforms",
            enabledTraits: ["CPU", "Drawing"]
        ),
        .trait(
            name: "WebGPU",
            description: "Picture WebGPU: the renderer on the browser's GPU through WebGPU, from WebAssembly",
            enabledTraits: ["CPU", "Drawing"]
        ),
        .trait(name: "PNG", description: "Picture PNG: a drawn raster as a PNG image of swift-w3c-png, and back"),
        .trait(name: "ISO_18004", description: "Picture ISO 18004: a QR code symbol drawn in ink, as dots and framed corner marks"),
        .trait(
            name: "FileCache",
            description: "Picture Store: drawn pictures kept in a file cache under a key of what decides their pixels",
            enabledTraits: ["CPU", "Coder"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/angle", branch: "main"),
        .package(url: "https://github.com/rule-codes/binary", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/coder", branch: "main"),
        .package(url: "https://github.com/rule-codes/direction", branch: "main"),
        .package(url: "https://github.com/rule-codes/geometry", branch: "main", traits: ["Affine"]),
        .package(url: "https://github.com/rule-codes/interface", branch: "main"),
        .package(url: "https://github.com/rule-codes/matrix", branch: "main", traits: ["Projection", "Quaternion", "Trigonometry"]),
        .package(url: "https://github.com/rule-codes/mesh", branch: "main"),
        .package(url: "https://github.com/rule-codes/noise", branch: "main"),
        .package(url: "https://github.com/rule-codes/numeric", branch: "main"),
        .package(url: "https://github.com/rule-codes/point", branch: "main", traits: ["Affine"]),
        .package(url: "https://github.com/rule-codes/polygon", branch: "main"),
        .package(url: "https://github.com/rule-codes/ray", branch: "main"),
        .package(url: "https://github.com/rule-codes/projection", branch: "main"),
        .package(url: "https://github.com/rule-codes/refraction", branch: "main"),
        .package(url: "https://github.com/rule-codes/shader", branch: "main", traits: ["Cardinal", "WebGPU"]),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-codes/attenuation", branch: "main"),
        .package(url: "https://github.com/rule-codes/studio", branch: "main"),
        .package(url: "https://github.com/rule-codes/bounding", branch: "main"),
        .package(url: "https://github.com/rule-codes/cache", branch: "main"),
        .package(url: "https://github.com/rule-codes/hash", branch: "main"),
        .package(url: "https://github.com/rule-codes/renderer", branch: "main"),
        .package(url: "https://github.com/rule-codes/threefry", branch: "main"),
        .package(url: "https://github.com/rule-codes/vector", branch: "main"),
        .package(url: "https://github.com/rule-codes/dependency", branch: "main"),
        .package(url: "https://github.com/rule-codes/iec-publications", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9923", branch: "main"),
        .package(url: "https://github.com/rule-codes/iec-61966-2-1", branch: "main", traits: ["Pixel"]),
        .package(url: "https://github.com/rule-codes/iso-14496-22", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-18004", branch: "main"),
        .package(url: "https://github.com/rule-codes/typesetting", branch: "main", traits: ["File"]),
        .package(url: "https://github.com/rule-codes/pixel", branch: "main"),
        .package(url: "https://github.com/rule-codes/raster", branch: "main", traits: ["CoreGraphics", "Pixel"]),
        .package(url: "https://github.com/rule-codes/color", branch: "main"),
        .package(url: "https://github.com/rule-codes/bottosson-oklab", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-compositing", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-png", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-cache", branch: "main"),
        .package(url: "https://github.com/rule-codes/nist-fips-180", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
    ],
    targets: [
        // What the GPU runs too: light, and Embedded Swift, so that `rule shader` can compile it.
        .target(
            name: "Picture Shader",
            dependencies: [
                .product(name: "Attenuation", package: "attenuation"),
                .product(name: "Bounding", package: "bounding"),
                .product(name: "Bottosson Oklab", package: "bottosson-oklab"),
                .product(name: "Geometry", package: "geometry"),
                .product(name: "Noise", package: "noise"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Refraction", package: "refraction"),
                .product(name: "Shader", package: "shader"),
                .product(name: "Studio", package: "studio"),
                .product(name: "W3C Compositing", package: "w3c-compositing"),
                .product(name: "Matrix", package: "matrix"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Vector", package: "vector"),
            ]
        ),
        .target(
            name: "Picture",
            dependencies: [
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .target(name: "Picture Shader"),
                .product(name: "Attenuation", package: "attenuation"),
                .product(name: "Angle", package: "angle"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Bottosson Oklab", package: "bottosson-oklab"),
                .product(name: "Color", package: "color"),
                .product(name: "Direction", package: "direction"),
                .product(name: "Geometry", package: "geometry"),
                .product(name: "IEC", package: "iec-publications"),
                .product(name: "IEC 61966-2-1", package: "iec-61966-2-1"),
                .product(name: "IEC 61966-2-1 Pixel", package: "iec-61966-2-1"),
                .product(name: "Matrix", package: "matrix"),
                .product(name: "Mesh", package: "mesh"),
                .product(name: "Noise", package: "noise"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Point", package: "point"),
                .product(name: "Projection", package: "projection"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Raster Pixel", package: "raster"),
                .product(name: "Refraction", package: "refraction"),
                .product(name: "Renderer", package: "renderer"),
                .product(name: "Studio", package: "studio"),
                .product(name: "Threefry", package: "threefry"),
                .product(name: "Typesetting", package: "typesetting"),
                .product(name: "Vector", package: "vector"),
                .product(name: "W3C Compositing", package: "w3c-compositing"),
                .product(name: "Interface", package: "interface"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        .target(
            name: "Picture Drawing",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "Interface", package: "interface"),
            ]
        ),
        .target(
            name: "Picture Dependency",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "Dependency", package: "dependency"),
            ]
        ),
        .target(
            name: "Picture CPU",
            dependencies: [
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .target(name: "Picture"),
                .target(name: "Picture Shader"),
                .target(name: "Picture Drawing"),
                .product(name: "Bounding", package: "bounding"),
                .product(name: "Cache", package: "cache"),
                .product(name: "Color", package: "color"),
                .product(name: "Direction", package: "direction"),
                .product(name: "Polygon", package: "polygon"),
                .product(name: "Refraction", package: "refraction"),
                .product(name: "Ray", package: "ray"),
                .product(name: "Numeric", package: "numeric"),
            ]
        ),
        .target(
            name: "Picture Coder",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "Binary", package: "binary"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Coder", package: "coder"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180"),
                .product(name: "Tagged", package: "tagged"),
            ]
        ),
        .target(
            name: "Picture Metal",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture CPU"),
                .target(name: "Picture Drawing"),
                .product(name: "Cache", package: "cache", condition: .when(traits: ["Metal"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Metal"])),
                .product(name: "Hash", package: "hash", condition: .when(traits: ["Metal"])),
                .product(name: "Shader", package: "shader", condition: .when(traits: ["Metal"])),
                .product(name: "Shader Metal", package: "shader", condition: .when(traits: ["Metal"])),
            ]
        ),
        .target(
            name: "Picture WebGPU",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture CPU"),
                .target(name: "Picture Drawing"),
                .product(name: "Shader", package: "shader", condition: .when(traits: ["WebGPU"])),
                .product(name: "Shader WebGPU", package: "shader", condition: .when(traits: ["WebGPU"])),
            ]
        ),
        .target(
            name: "Picture PNG",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["PNG"])),
                .product(name: "IEC", package: "iec-publications", condition: .when(traits: ["PNG"])),
                .product(name: "IEC 61966-2-1", package: "iec-61966-2-1", condition: .when(traits: ["PNG"])),
                .product(name: "W3C PNG", package: "w3c-png", condition: .when(traits: ["PNG"])),
            ]
        ),
        .target(
            name: "Picture ISO 18004",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "ISO 18004", package: "iso-18004", condition: .when(traits: ["ISO_18004"])),
            ]
        ),
        .target(
            name: "Picture Store",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture CPU"),
                .target(name: "Picture Coder"),
                .product(name: "File Cache", package: "file-cache", condition: .when(traits: ["FileCache"])),
            ]
        ),
        // The pictures every GPU renderer is held to the renderer in pure Swift by, for its tests and for the WebGPU fixture.
        .target(
            name: "Picture Sample",
            dependencies: [
                .target(name: "Picture"),
                .product(name: "Numeric", package: "numeric"),
            ]
        ),
        .target(
            name: "Picture Test Support",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture Coder"),
                .target(name: "Picture Sample"),
                .target(name: "Picture Drawing"),
                .product(name: "Byte Test Support", package: "byte"),
                .product(name: "IETF RFC 9923 Test Support", package: "ietf-rfc-9923"),
            ],
            path: "Tests/Support"
        ),
        .executableTarget(
            name: "Picture WebGPU Fixture",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture CPU"),
                .target(name: "Picture WebGPU"),
                .target(name: "Picture Sample"),
                .product(name: "Shader", package: "shader"),
                .product(name: "Shader WebGPU", package: "shader", condition: .when(traits: ["WebGPU"])),
            ],
            path: "Tests/Picture WebGPU Fixture",
            swiftSettings: [.enableExperimentalFeature("Extern")]
        ),
        .testTarget(
            name: "Picture Tests",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture Test Support"),
                .product(name: "Bottosson Oklab", package: "bottosson-oklab"),
                .product(name: "ISO 14496-22 Test Support", package: "iso-14496-22"),
                .product(name: "Numeric", package: "numeric"),
            ]
        ),
        .testTarget(
            name: "Picture CPU Tests",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture Test Support"),
                .target(name: "Picture CPU"),
                .target(name: "Picture Drawing"),
                .target(name: "Picture Dependency"),
                .product(name: "Color", package: "color"),
                .product(name: "Dependency", package: "dependency"),
                .product(name: "IETF RFC 9923", package: "ietf-rfc-9923"),
                .product(name: "ISO 14496-22 Test Support", package: "iso-14496-22"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Vector", package: "vector"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
        .testTarget(
            name: "Picture WebGPU Tests",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture CPU"),
                .target(name: "Picture Sample"),
                .target(name: "Picture WebGPU"),
            ]
        ),
        .testTarget(
            name: "Picture Metal Tests",
            dependencies: [
                .target(name: "Picture"),
                .target(name: "Picture Test Support"),
                .target(name: "Picture Shader"),
                .target(name: "Picture Metal"),
                .target(name: "Picture Drawing"),
                .target(name: "Picture CPU"),
                .product(name: "Shader", package: "shader"),
                .product(name: "Threefry", package: "threefry"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
        .testTarget(
            name: "Picture Coder Tests",
            dependencies: [
                .target(name: "Picture Coder"),
                .target(name: "Picture Test Support"),
                .product(name: "Byte", package: "byte"),
                .product(name: "IETF RFC 9923", package: "ietf-rfc-9923"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180"),
            ]
        ),
        .testTarget(
            name: "Picture Store Tests",
            dependencies: [
                .target(name: "Picture Store"),
                .target(name: "Picture CPU"),
                .product(name: "File Cache", package: "file-cache", condition: .when(traits: ["FileCache"])),
            ]
        ),
        .testTarget(
            name: "Picture ISO 18004 Tests",
            dependencies: [
                .target(name: "Picture ISO 18004")
            ]
        ),
        .testTarget(
            name: "Picture PNG Tests",
            dependencies: [
                .target(name: "Picture PNG"),
                .product(name: "IEC", package: "iec-publications"),
                .product(name: "IEC 61966-2-1", package: "iec-61966-2-1"),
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
