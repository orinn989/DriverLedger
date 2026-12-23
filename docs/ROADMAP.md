# Roadmap

| Phase | Scope |
| --- | --- |
| 0 | Audit the environment and initialize Git, project guidelines, scripts and documentation |
| 1 | Swift package, Xcode project, native navigation and design system, demo-backed dashboard and read-only screens, portable tests and Simulator smoke test |
| 2 | SwiftData models, local repositories, migrations and offline integration tests |
| 3 | Trip create, edit, delete, detail, filtering and sorting |
| 4 | Transactions, user categories, payment and commission settlement, and full financial calculations |
| 5 | Publish persisted dashboard metrics, broader report periods and analytics |
| 6 | Multiple vehicles, maintenance, expenses and expiry management |
| 7 | Vietnamese voice input, maps, notifications, exports and optional app locking |
| 8 | CloudKit, local-first sync, reconciliation and portable backup |
| 9 | Accessibility and performance QA, physical-device testing, release signing and requested store assets |

## Phase 2 sequence

Status: steps 1 to 4 are implemented, with step 1 verified on macOS CI. Steps 2 to 4 await Xcode CI. Step 5 tests are in `DriveLedgerTests` and await Xcode CI. Step 6 remains.

1. Verify the baseline on the macOS CI workflow and resolve iOS compiler or Simulator issues surfaced there.
2. Define the first SwiftData versioned schema for trips and standalone transactions. Choose explicit field defaults and document the model-to-domain mapping.
3. Initialize a local-only `ModelContainer` at the app boundary and replace `EmptyLedgerRepository` with an injected SwiftData adapter. Preserve the isolated demo source, including an empty live store on first launch.
4. Implement repository writes by stable UUID and atomic fixture upserts for integration tests. Keep UI editing for the relevant later phases.
5. Exercise round-tripping through a temporary disk store, duplicate handling, save failures and offline reads in XCTest. Add a migration plan with the first schema version and document upgrade behavior.
6. Re-run the Linux checks and Xcode CI. Verify the dashboard and reports read the same stored records before starting trip CRUD.
