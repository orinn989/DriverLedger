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
