// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PackageName",
    dependencies: [
        .package(url: "https://github.com/onevcat/Kingfisher", from: "8.17.2"),
        .package(url: "https://github.com/firebase/firebase-ios-sdk", from: "13.3.0", traits: [])
    ]
)
