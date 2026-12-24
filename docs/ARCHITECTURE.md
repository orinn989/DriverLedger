# Architecture

DriveLedger uses a native iOS 17 app and a local Swift 6 package. SwiftPM lets the domain compile and test on Linux. The checked-in Xcode project links the package locally and builds the app and its UI test target.

| Location | Responsibility |
| --- | --- |
| `Sources/DriveLedgerDomain` | Value models, VND validation and formatting, the calendar, the repository protocol, and financial aggregation |
| `DriveLedger/App` | App entry point, dependency injection, per-tab navigation stacks, shared loading state, and SwiftUI previews |
| `DriveLedger/Data` | SwiftData schema v1 and migration plan (`LedgerSchema.swift`), local-only store factory (`LedgerStore.swift`), `SwiftDataLedgerRepository` (reads and UUID upserts), an unavailable-store fallback, the empty repository kept for previews, and the isolated, deterministic demo repository |
| `DriveLedger/Core/DesignSystem` | Adaptive colors, cards, shared view states, and Vietnamese presentation labels |
| `DriveLedger/Features` | Dashboard, trips, transactions, reports, and settings screens |
| `Tests/DriveLedgerDomainTests` | Portable XCTest suite |
| `DriveLedgerTests` | Hosted XCTest bundle for the SwiftData repository, run by the shared scheme |
| `DriveLedgerUITests` | Xcode Simulator test for navigation and the demo lifecycle |

`ProductionEnvironment.swift` builds the production `AppEnvironment` from the SwiftData container; if the store cannot open, live reads fail with a retryable error and the store file stays untouched. `AppEnvironment` supplies an async `LedgerRepository` and a clock to the main-actor `LedgerViewModel`. The selected repository returns a value snapshot. The model captures the reference date before the read, validates snapshot identifiers, and prepares reports for the displayed periods. SwiftUI views render the same presentation model across tabs. Changing the mode restarts the async load and resets record navigation so a previous demo detail cannot persist into the live view.

The repository reads a snapshot at this scale. Introduce bounded fetches or pagination alongside the real history screens when volume justifies it. Persisted models and contexts belong in the data adapter. The domain and views consume mapped value types.

Phase 3 adds `LedgerWritingRepository` for async trip save/delete. The adapter validates the edited trip and checks prospective all-time totals before saving, preventing a successful write from making reports unreadable through overflow. `TripDraft` handles Vietnamese whole-VND input, route/date/distance validation and stable identity; `TripQuery` owns deterministic search/filter/sort. Views receive mutation closures from `AppCoordinator`; they never open a container. `LedgerViewModel` rejects demo writes and refreshes all tabs after persistence. Forms retain input on save errors, guard unsaved edits and confirm deletion.

Phase 4 extends the write boundary with `LedgerFinanceRepository`. `LedgerSettlementReporting` validates payment/category links and computes cash and outstanding balances separately from operating profit. `LedgerPresentation` caches both accrual and cash results for the displayed periods. Transaction screens receive save/delete closures; category and settlement views consume the injected observable view model. `LedgerSchemaV2` adds metadata tables without changing v1 record shapes. All persistence work uses disposable operation contexts with autosave disabled, and no persistent models cross into views.

Phase 5 caches all seven preset reports and cash summaries from one immutable snapshot. `ReportDateRange` bounds custom calendar intervals, and `LedgerAnalytics` supplies checked platform/category breakdowns and profit comparisons. `LedgerReport.chartBuckets()` groups long series without changing financial totals; the chart includes years for weekly/monthly labels to avoid collapsing dates from different years.

Phase 6 adds `LedgerVehicleRepository` and schema v3 for vehicle links, maintenance metadata and deadlines. Phase 7 injects the notification scheduler at the app boundary; speech, maps/location and authentication stay in the Apple target and request access only when invoked. `LedgerPresentationBuilder` prepares immutable current/prior reports and display ordering on its own actor. Views share that value across tabs.

Phase 8 adds `LedgerArchiveRepository` with atomic compare-and-swap replacement. `LedgerBackup` and `LedgerReconciler` are portable domain services; `LedgerArchiveFiles` bounds file reads and maintains a protected pre-restore copy. The optional `LedgerCloudSynchronizing` adapter is constructed only when a container is configured, uses private CloudKit and explicit preview/confirmation, and never changes the local SwiftData configuration. See BACKUP_AND_SYNC.md for merge and partial-failure behavior. CSV preparation also runs off the main actor.
