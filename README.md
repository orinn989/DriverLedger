# DriveLedger

DriveLedger is a native Vietnamese iPhone app for taxi drivers to understand trips, income, expenses, and operating profit in VND.

Phase 0 and Phase 1 establish the Swift 6 and SwiftUI foundation for iOS 17+. The app opens to an empty ledger. Choose **Xem chế độ demo** on **Tổng quan** to explore sample trips, transactions, and reports. Turn demo mode off under **Cá nhân**. The demo preference is stored on the device.

## Development

On Linux with Swift 6 and swift-format:

```bash
scripts/validate_swift.sh
```

On macOS with Xcode 16+ and an iOS Simulator runtime:

```bash
open DriveLedger.xcodeproj
scripts/build_ios.sh simulator
scripts/test_ios.sh
```

The shared [iOS CI workflow](.github/workflows/ios-ci.yml) runs an Xcode simulator build and UI test on macOS. See [Build and signing](docs/BUILD_IOS.md) for archiving, distribution, and the **Build iOS Apps** plugin's Simulator Browser.

## Project guide

| Topic | Documentation |
| --- | --- |
| Swift modules, repository boundary and app environment | [Architecture](docs/ARCHITECTURE.md) |
| SwiftData plan, schema and CloudKit constraints | [Database design](docs/DATABASE_DESIGN.md) |
| VND, revenue, commission and date rules | [Financial rules](docs/FINANCIAL_RULES.md) |
| Design system, demo and accessibility | [UI and UX](docs/UI_UX_GUIDE.md) |
| Linux and macOS setup | [Development setup](docs/DEVELOPMENT_SETUP.md) |
| Validation by environment | [Testing](docs/TESTING.md) |
| Phases and exact Phase 2 sequence | [Roadmap](docs/ROADMAP.md) |
| Repository conventions | [AGENTS.md](AGENTS.md) |
