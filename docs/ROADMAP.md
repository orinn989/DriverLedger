# Roadmap

## Active target: phone-friendly web / PWA

The user replaced the iOS/Sideloadly delivery target with a website to bookmark or add to their phone's home screen. Implement in `web/`, keep all native source intact, reuse the financial contract and provide a deployed URL. The web app uses exact checked Int64 VND, Vietnam calendar boundaries, asynchronous local IndexedDB storage, explicit read-only demo, trip/transaction/payment/vehicle management, reports, CSV and validated backup/restore. Browser-only reminders and typed/dictation fallbacks replace native-only integrations; do not promise scheduled notifications while closed. Store no personal ledger data on the server. The historical native phases below remain a record of previous work, not the active delivery gate.

GitHub Actions builds and tests the static PWA, publishes the verified release to GitHub Pages, and the authorized Hardcore VPS pulls it atomically. The primary URL is `https://easyhouse.site/DriverLedger/`; `https://orinn989.github.io/DriverLedger/` remains the publishing channel and fallback. No Apple signing, CloudKit or ledger backend account is required. See [WEB.md](WEB.md) for use, backups and deployment; [WORK_LOG.md](WORK_LOG.md) records the current verification checkpoint.

| Web delivery item | State |
| --- | --- |
| Navigation, responsive Vietnamese UI, light/dark, explicit read-only demo | Implemented and tested |
| Durable local repository, rollback, stale-tab protection | Implemented and tested |
| Trips, transactions/categories, payouts/commissions | Implemented and tested |
| Calendar/custom reports, comparisons, chart, platform/category breakdown, CSV | Implemented and tested |
| Vehicles, archive, maintenance, odometers and in-app deadlines | Implemented and tested |
| Validated JSON preview/merge/replace and atomic recovery | Implemented and tested |
| Offline app shell, explicit updates and home-screen metadata | Implemented and tested in browsers |
| Browser QA, screenshot artifacts and GitHub Pages automation | Complete: [green run #1](https://github.com/orinn989/DriverLedger/actions/runs/51628168400), 26 unit/storage + 22 browser tests, 10 PNGs; public URL and offline behavior verified on WebKit/Chromium |
| Hardcore VPS hosting and automated update | Complete: easyhouse.site HTTPS, HTTP redirects, WebKit/Chromium persistence and offline checks passed; automatic two-minute update service active. See [VPS.md](VPS.md) and [WORK_LOG.md](WORK_LOG.md). |
| Physical iPhone home-screen install and VoiceOver | Requires the user's device; not claimed as tested |

Native-only speech recognition, scheduled notifications, biometric lock and CloudKit are replaced by documented browser alternatives or excluded from this local web scope. This is not a claim that native Phase 1–9 release acceptance is complete.

## Historical native roadmap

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

Personal-install scope clarified by the user: no iCloud/CloudKit or paid Apple Developer account is required. Deliver a real iPhoneOS unsigned Release IPA from GitHub Actions for local signing/installing with Sideloadly. Keep iOS 17/Swift 6, offline data and backup; keep the optional cloud adapter disabled and its Settings link hidden. Paid signing/App Store work and production CloudKit activation are outside this requested delivery. See [SIDELOADLY.md](SIDELOADLY.md).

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

Run #13 at `fe474b9` passed Linux/macOS Swift validation, Simulator build and all 20 repository integration tests, including real v1/v2 migrations, settlement/vehicle persistence and failed-save rollback. Demo and vehicle relaunch UI tests passed. Three other UI flows failed: a persisted-row snapshot timeout, duplicate nested delete-confirmation matches and a text field without focus. Both XCTest and four-PNG artifacts uploaded before the job timed out during cleanup. The demo dashboard, persisted report and vehicle PNGs were inspected at normal text size; this is not largest-text/dark verification.

Phase 7 (`af3d755`) implements explicit speech/maps, opt-in reminders, CSV and optional device authentication; hosted capability and native/device verification remain pending. Phase 8 (`5a49f34` plus review follow-up) implements validated JSON backup/recovery, atomic stale-safe restore, deterministic three-way reconciliation and gated manual private CloudKit. The user has no Apple Developer team and requested local completion with iCloud prepared for later, so default builds never initialize a cloud container. See [DEVICE_FEATURES.md](DEVICE_FEATURES.md) and [BACKUP_AND_SYNC.md](BACKUP_AND_SYNC.md).

Phase 9 (`c147eba` plus follow-up) prepares largest-text light/dark audit captures, a 10,000-trip functional scale test, background report/CSV preparation and unsigned Release compilation. Local validation passes 48 portable tests including exact Int64.max backup, old metadata and rejection of imported text that persistence would normalize. Current CI follow-up narrows UI queries and handles actual nested confirmation/focus behavior found in #13. ARM #14 passed Linux but was superseded while queued; #15 also passed Linux and is awaiting Apple capacity. No phase is closed solely on code presence.

Physical iOS 17 testing, actual native authorization/delivery, Instruments profiling, signed release and production CloudKit two-device checks remain unverified. See [RELEASE_QA.md](RELEASE_QA.md). Continue current Apple CI and inspect results/PNGs before marking local implementation complete.

Apple follow-up: #16 passed Swift validation but found an SDK Sendable annotation gap for `MKLocalSearch.Response`; apply the scoped MapKit compatibility import. #17 on macos-26 passed the complete current Debug app build and is running hosted tests. Release/UI/audit results remain pending.

Run #19 at `165d6ea` supplies current Apple evidence: Debug/Release compilation, 48 domain tests, all 27 hosted tests, and all five business UI flows passed, including persisted parity after relaunch. The only failed UI case was largest-text contrast in the native unselected tab bar. A follow-up improves adaptive text/tab contrast and separates light/dark dashboard/Settings audits; QA remains open until it passes. Native opt-in/auth/cloud guards and atomic backup restore are now covered by passing hosted tests; actual hardware/CloudKit delivery is still external.
