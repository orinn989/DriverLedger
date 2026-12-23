# Testing

| Environment | Command or activity | Coverage |
| --- | --- | --- |
| Linux or macOS, Swift 6 | `scripts/validate_swift.sh` | Formatter lint, Swift source syntax, portable XCTest, platform-independent app boundary type checks |
| macOS with Xcode | `scripts/build_ios.sh simulator` | iOS framework type-checking, asset compilation and linking |
| macOS with Simulator | `scripts/test_ios.sh` | `DriveLedgerTests` runs SwiftData repository integration tests (temporary disk store, reopening, UUID upsert, duplicate input, invalid stored rows, report parity with the source snapshot, migration plan baseline). `DriveLedgerUITests` covers five-tab navigation, demo activation, sample labels, period picker visibility, return to empty live data, and a dashboard screenshot attached to the result bundle |
| macOS with Xcode Canvas | App previews in `DriveLedger/App/LedgerPreviews.swift` | Demo, empty, load failure, reports, dark mode and accessibility text |
| Real iPhone | Manual QA as features arrive | VoiceOver and layout on hardware, device authentication, speech, location, notification permissions |
| Signed devices with iCloud | Phase 8 integration QA | Sync delivery, offline durability, account changes, remote duplicates and conflicting edits |

Run `swift test` at the repository root for focused domain checks. The suite covers commission and operating expense reconciliation, cancelled and incomplete trip exclusion, duplicate IDs, missing and invalid distance, zero and negative values, large VND amounts and overflow, Vietnamese currency formatting, daily and monthly boundaries, and daily report reconciliation.

Phase 2 repository integration tests live in `DriveLedgerTests/LedgerRepositoryTests.swift` and use a temporary disk store per test. A forced save failure is not simulated yet. Rollback is exercised through duplicate-input rejection. Migration tests should exercise a real previous-schema fixture once there is a schema change.
