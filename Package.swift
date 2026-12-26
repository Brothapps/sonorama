// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "Sonorama", platforms: [.macOS("14.4")], targets: [.executableTarget(name: "Sonorama", path: "Sources/Sonorama", exclude: ["Resources"])])
