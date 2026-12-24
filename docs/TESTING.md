# Testing

| Environment | Command or activity | Coverage |
| --- | --- | --- |
| Linux or macOS, Swift 6 | `scripts/validate_swift.sh` | Formatter lint, Swift source syntax, portable XCTest, platform-independent app boundary type checks |
| macOS with Xcode | `scripts/build_ios.sh simulator` | iOS framework type-checking, asset compilation and linking |
| macOS with Simulator | `scripts/test_ios.sh` | `DriveLedgerTests` runs SwiftData repository integration tests (temporary disk store, reopening, trip and transaction UUID upserts, duplicate batch rejection, actual save failure rollback, invalid stored rows, report parity, migration v1 baseline). `DriveLedgerUITests` covers five-tab navigation, isolated demo mode, empty live data, and dashboard/report parity from a persisted fixture before and after app relaunch |
| GitHub Actions | `.github/workflows/ios-ci.yml` | Linux Swift 6.2.3 validation, macOS validation, Simulator build, repository/UI tests, XCTest bundle and standalone PNG screenshot artifacts |
| macOS with Xcode Canvas | App previews in `DriveLedger/App/LedgerPreviews.swift` | Demo, empty, load failure, reports, dark mode and accessibility text |
| Real iPhone | Manual QA as features arrive | VoiceOver and layout on hardware, device authentication, speech, location, notification permissions |
| Signed devices with iCloud | Phase 8 integration QA | Sync delivery, offline durability, account changes, remote duplicates and conflicting edits |

Run `swift test` at the repository root for focused domain checks. The suite covers commission and operating expense reconciliation, cancelled and incomplete trip exclusion, duplicate IDs, missing and invalid distance, zero and negative values, large VND amounts and overflow, Vietnamese currency formatting, daily and monthly boundaries, and daily report reconciliation.

Phase 3 adds portable tests for whole-VND entry, draft identity/round-trip, required routes, completion dates, finite distance, overflow and combined Vietnamese search/filter/sort. Repository tests cover durable create/update/delete, repeated deletion and aggregate-overflow rejection before mutation. The Simulator CRUD test creates, edits, deletes and relaunches in its isolated store; the demo test verifies editing controls remain hidden.

Phase 4 adds settlement tests for withheld/separate commission, partial payments, actual cash dates, half-open boundaries, outstanding balances, overpayments, incomplete trips, duplicate/missing references, category-kind constraints and one-time expense recognition. Transaction draft/query tests cover Vietnamese entry and category filters. Apple integration tests migrate a real v1 store, round-trip categories/assignments/payments, preserve transactions when deleting categories, cascade trip deletions and reject edits that invalidate existing payments. A Simulator test creates/deletes an independent expense and settles a stored trip; `settled-trip` is retained as PNG evidence.

Phase 5 tests cover expanded Vietnam calendar presets, preceding periods across year boundaries, inclusive custom end dates, range bounds, platform/category reconciliation, signed profit-delta overflow and multi-year chart buckets. Chart aggregation preserves checked whole-VND totals while limiting rendered bars to daily/weekly/monthly groups as the selected range grows.

Phase 6 adds portable vehicle-link, archive-history, one-time maintenance cost, odometer and Vietnam deadline tests. Repository tests cover real v2→v3 migration, atomic maintenance/expense round-trip, cascaded link cleanup and persisted deadlines/archival. A Simulator test creates a vehicle under Settings and reopens the app; `vehicle-summary` is retained for review. UI tests stop at the first failed assertion to avoid long cascades of invalid gestures.

Phase 7 adds portable CSV quoting/formula/period tests and Vietnam reminder timing tests. Hosted capability-boundary tests inject a reminder recorder and authentication callback: loading must not request opt-in, explicit live actions can enable/disable reminders, demo actions cannot, and authentication is required to enable, unlock or disable app locking. Real microphone, location, notifications and device authentication need the checks in [Device features](DEVICE_FEATURES.md).

CI runs repository/migration tests before UI tests into separate result bundles, so a UI automation failure does not hide the persistence result. PNG export uses the UI bundle.

Phase 8 adds full-graph JSON round-trip, malformed/unsupported/negative input rejection, deterministic independent changes, concurrent edit/delete and cross-record conflict tests. Hosted restore tests cover disk durability, repeated replacement without duplicates, stale-preview rejection and actual read-only-store rollback. CloudKit stays disabled until configured and needs external two-device verification.

Phase 9 adds a 10,000-trip functional scale test, Release Simulator compilation, largest-text light/dark captures and unsuppressed contrast/description/trait audits. See [Release QA](RELEASE_QA.md) for the distinction between automated checks and physical-device acceptance. Release has no test fixture or appearance override.

Phase 2 repository integration tests live in `DriveLedgerTests/LedgerRepositoryTests.swift`. The save-failure test writes a temporary disk store, opens it with `allowsSave: false`, then attempts updates and inserts in both record types. It verifies the error, rollback in the same repository and unchanged data after reopening. Duplicate-input tests verify rejection before mutation; they do not exercise rollback. Migration tests should exercise a real previous-schema fixture once there is a schema change.

The persisted UI test launches Debug with a fresh UUID in `DRIVELEDGER_UI_TEST_STORE_ID` and demo disabled. `UITestEnvironment.swift` seeds only that test's temporary disk store. A fixed date and a small fixture produce 300,000 VND revenue, 52,000 VND operating expenses, 48,000 VND commission and 200,000 VND profit. The test checks today's dashboard and report profit, trip/transaction visibility and the same totals after terminating and relaunching without reseeding. Release builds exclude this fixture and launch configuration.

Tests retain named screenshots with `.keepAlways`. To export them on macOS after testing:

```bash
RESULT_BUNDLE_PATH=build/test-results/DriveLedger.xcresult scripts/test_ios.sh
RESULT_BUNDLE_PATH=build/test-results/DriveLedger.xcresult bash scripts/export_simulator_screenshots.sh
```

The workflow exports attachments even after test failures and uploads `ios-simulator-screenshots` alongside `ios-test-results`. PNG files appear under `build/screenshots/`; `manifest.json` maps the exported filenames to tests and names such as `demo-dashboard`, `persisted-dashboard` and `persisted-reopened-dashboard-report`. Missing PNG files fail the export step. A failed build may have no result bundle or screenshot artifact.

Simulator tests run serially with XCTest timeouts enabled (600 seconds per test by default, maximum 900 seconds). The Intel runner's persisted UI test took 272 seconds in run #9, so a 180-second limit is insufficient. Simulator discovery/startup is separate from each test's execution allowance. The CI job has a 60-minute overall limit so completed test artifacts can upload after long Intel diagnostics. Screenshot artifacts also retain exported text issue descriptions when available.

Run #9 passed both UI tests and exported five PNGs, but exposed a failed-save context-cache leak and non-deterministic floating-point distance aggregation. Repository operations now use fresh contexts with autosave explicitly disabled, and trip aggregation uses UUID order. The regression tests must pass in a subsequent run before Phase 2 is closed.
