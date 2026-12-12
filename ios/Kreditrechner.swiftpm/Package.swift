// swift-tools-version: 5.8

// Projekt für Swift Playgrounds (iPad) und Xcode (Mac).
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Kreditrechner",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .iOSApplication(
            name: "Kreditrechner",
            targets: ["AppModule"],
            bundleIdentifier: "de.sscheffler.kreditrechner",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
            accentColor: .presetColor(.blue),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
