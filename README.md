# DriveLedger

DriveLedger is a native Vietnamese iPhone app for taxi drivers to understand trips, income, expenses, and operating profit in VND.

DriveLedger uses Swift 6 and SwiftUI on iOS 17+. The app opens to an empty local SwiftData ledger. Under **Chuyến xe**, add, edit or delete trips and search/filter the history; the dashboard and reports refresh from stored records. Choose **Xem chế độ demo** on **Tổng quan** to explore isolated sample data, and turn it off under **Cá nhân** to return to your own ledger. Demo data is read-only.

**Thu chi** records independent income and expenses with user categories. **Thanh toán và công nợ** inside each trip records partial receipts and commission payments. Reports show operating profit separately from actual cash and outstanding balances, with Vietnamese VND/date formatting.

Reports include daily, weekly, monthly, yearly and custom date ranges, previous-period profit comparison and platform/category breakdowns. Longer charts group weeks or months while retaining exact VND totals.

Under **Cá nhân → Phương tiện**, manage vehicles, odometers, maintenance expenses and insurance/inspection deadlines. Assign a vehicle from trip detail to review its own financial history. Archived vehicles retain their records.

Trip route entry supports explicit Vietnamese speech and map lookup. Settings offers CSV reports, full JSON backup/restore and optional device authentication. Local data works offline. iCloud is prepared but disabled until a registered container and Apple signing team are configured; see [Backup and sync](docs/BACKUP_AND_SYNC.md). Device/release checks are tracked in [Release QA](docs/RELEASE_QA.md).

For personal installation, GitHub Actions **iPhone IPA for Sideloadly** builds an unsigned Release IPA for a real iPhone. Download its **DriveLedger-unsigned-iPhone** artifact and sign/install locally using Sideloadly and a free Apple ID. DriveLedger needs no iCloud account or paid Developer team for this local workflow. See [Cài bằng Sideloadly](docs/SIDELOADLY.md).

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

The shared [iOS CI workflow](.github/workflows/ios-ci.yml) validates Swift on Linux and macOS, builds for Simulator, runs repository/UI tests and exports PNG screenshots. See [Build and signing](docs/BUILD_IOS.md) for archiving, distribution, and the **Build iOS Apps** plugin's Simulator Browser.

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
