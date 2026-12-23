# Development setup

## Linux

The initial environment was Ubuntu 24.04 x86_64 with Git and Python 3. A verified Swift 6.2.3 toolchain from Swift.org was installed under the local user's home directory for development. Xcode and Apple platform SDKs require macOS.

Install Swift 6 using [Swift.org's Ubuntu instructions](https://www.swift.org/install/linux/ubuntu/24_04/) and add the toolchain directory containing `swift`, `swiftc`, and `swift-format` to your PATH. The project has zero third-party Swift dependencies.

```bash
swift --version
swift format --version
swift format format --in-place --recursive Package.swift Sources Tests DriveLedger DriveLedgerTests DriveLedgerUITests
scripts/validate_swift.sh
```

Linux executes lint, Swift source parsing, portable XCTest, and type-checking for platform-independent app files. The checked-in project can be edited and inspected as text on Linux. Apple SDK linking and Simulator execution go through Xcode on the hosted macOS workflow or a Mac.

## macOS

Install Xcode 16 or newer and an iOS Simulator runtime. The Swift package targets macOS 14 or newer for host-side verification and the app targets iOS 17 or newer. Select Xcode as the active developer directory and finish Xcode's first-launch setup. Open `DriveLedger.xcodeproj` and select the shared **DriveLedger** scheme. See [Build and signing](BUILD_IOS.md) for the scripts and plugin workflow.

## Permissions

Phase 1 requests no device permissions. Its privacy manifest declares app-only defaults access for the demo toggle. Introduce Vietnamese purpose strings alongside each feature's permission prompt. Use `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` for voice input, `NSLocationWhenInUseUsageDescription` for map-assisted pickup and destination entry, and `NSFaceIDUsageDescription` for optional app locking. Local notifications ask through the notification authorization API. CloudKit configuration is part of Phase 8. [Apple's required reason API guidance](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons)
