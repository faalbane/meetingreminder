// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "MeetingReminder",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "MeetingReminder", targets: ["MeetingReminder"])],
    targets: [
        .executableTarget(name: "MeetingReminder"),
        .testTarget(name: "MeetingReminderTests", dependencies: ["MeetingReminder"]),
    ]
)
