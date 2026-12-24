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

## Validation checkpoint — 2026-12-24

Phase 1 is complete against its roadmap scope. [iOS CI run #6](https://github.com/orinn989/DriverLedger/actions/runs/51271664160) at commit `02cc7d6` succeeded after the Simulator smoke test fix. The Swift package, shared project, native five-tab UI, demo isolation, portable tests and read-only screens are in place.

Phase 2 is in progress. [Run #7](https://github.com/orinn989/DriverLedger/actions/runs/51275553588) at `96964bb` and [run #8](https://github.com/orinn989/DriverLedger/actions/runs/51278458288) at `e2a7aa3` succeeded. Run #8 passed Swift validation, the Simulator build, all seven SwiftData repository XCTest cases and the UI smoke test, including stored-data report parity. The XCTest artifact includes a real demo dashboard screenshot. Local Windows has no Xcode or Swift toolchain; the separate Linux validation has not been rerun. Full visual accessibility and physical-device QA remain in Phase 9.

## Phase 2 sequence

Status: steps 1–4 are implemented and verified on macOS CI. Step 5 now includes a forced read-only-store save failure with rollback and disk preservation, transaction upserts and duplicate batch rejection. Step 6 now includes a Debug-only persisted-data UI fixture checked before and after app relaunch, a Linux CI job and standalone Simulator PNG export. These additions await a fresh GitHub Actions run before Phase 2 is marked complete.

1. Verify the baseline on the macOS CI workflow and resolve iOS compiler or Simulator issues surfaced there.
2. Define the first SwiftData versioned schema for trips and standalone transactions. Choose explicit field defaults and document the model-to-domain mapping.
3. Initialize a local-only `ModelContainer` at the app boundary and replace `EmptyLedgerRepository` with an injected SwiftData adapter. Preserve the isolated demo source, including an empty live store on first launch.
4. Implement repository writes by stable UUID and atomic fixture upserts for integration tests. Keep UI editing for the relevant later phases.
5. Exercise round-tripping through a temporary disk store, duplicate handling, save failures and offline reads in XCTest. Add a migration plan with the first schema version and document upgrade behavior.
6. Re-run the Linux checks and Xcode CI. Verify the dashboard and reports read the same stored records before starting trip CRUD.

## Expanded work authorization

The user requested autonomous completion of the Phase 1–9 roadmap on 2026-12-24, including commits and pushes to `origin/main`. Phase 3 trip CRUD is prepared while the Phase 2 Simulator run completes. Local WSL Swift 6.2.3 validation passes 21 domain tests, parsing and boundary type checks. Apple verification remains on GitHub Actions. Track resumable progress and external account/device blockers in [WORK_LOG.md](WORK_LOG.md).

Run #9 passed the two persisted/demo UI tests and exported five PNGs. It exposed a failed-save context-cache leak and fetch-order-dependent floating-point distance totals; fixes plus Phase 3 CRUD are being verified in [run #10](https://github.com/orinn989/DriverLedger/actions/runs/51529291384). Linux validation in that run passed. Phase 4 transaction/category/settlement code and schema v2 migration coverage are prepared next; they remain unverified on Apple until a fresh run.

Phase 5 code adds expanded calendar/custom periods, cached persisted summaries, prior-period comparison and platform/category analytics. Local validation passes 35 portable tests, including long-chart reconciliation. Phase 4/5 will be pushed for Apple verification after run #10 returns.

Phase 6 code adds vehicles and archival, per-vehicle linked reports, maintenance costs posted once as independent expenses, odometer validation and expiry management. Schema v3 retains all prior entities and adds vehicle metadata tables. Local validation passes 38 portable tests; real v1/v2 migration and new vehicle UI checks still need the next Apple CI run. Phase 7–9 remain outstanding.

Run #10 passed Linux/macOS validation, the Simulator build and all 13 repository tests, including the two regressions discovered in #9. Its UI tests failed with snapshot/launch/termination errors on the Intel Simulator, so Apple UI verification remains open. The next run preboots the Simulator and stops UI tests at the first failure; use the ARM runner option to investigate the failure independently.

## Current verification — resumed 2026-12-24

Runs #11/#12 failed compilation on four incorrect `NavigationLink` initializers. `fe474b9` replaces them with destination/Label closures; [run #13](https://github.com/orinn989/DriverLedger/actions/runs/51570256190) has passed Linux validation and Simulator build and is running Apple tests. Phase 2–6 verification is still open until those results are inspected.

Phase 7 implementation (`af3d755`) adds explicit Vietnamese speech/map entry, opt-in deadline notifications, CSV export and optional device authentication with privacy protection for editing sheets. Hosted capability tests and the new Apple integrations still require fresh CI/device verification; see [DEVICE_FEATURES.md](DEVICE_FEATURES.md).

Phase 8 implements validated JSON backup/restore with a protected recovery copy and stale-preview rejection, atomic whole-graph replacement, deterministic three-way merge and an optional private CloudKit adapter. Local validation passes 45 portable tests. CloudKit stays disabled in the default build. The user confirmed there is no Apple Developer team and requested local completion with configuration prepared for later. See [BACKUP_AND_SYNC.md](BACKUP_AND_SYNC.md). Actual CloudKit account/signing/two-device verification and Phase 9 QA remain open.

Phase 9 automation is prepared: a 10,000-trip functional scale check, largest-text light/dark screenshots and accessibility audits, background presentation/CSV preparation, and unsigned Release Simulator compilation. Local validation passes 46 portable tests. These changes still need current Apple CI results and screenshot inspection. Physical iOS 17 testing, Instruments profiling, signing and store submission remain external; see [RELEASE_QA.md](RELEASE_QA.md). No phase is closed solely on code presence.

Post-review backup checks also preserve exact `Int64.max` and accept older optional schema metadata while rejecting future schemas (47 local portable tests). Restore previews show existing and incoming counts; cloud conflict previews show both sides and disallow unresolved merge confirmation. Run #13 finished its combined tests with a failure while exporting PNGs successfully; inspect its logs/artifacts before assigning repository/UI status. Run #14 Linux passed, with ARM queued before this follow-up.
