# DriverLedger work log

## Authorization and constraints

The user expanded the request on 2026-12-24 to complete the entire Phase 1–9 roadmap autonomously, with commits for completed work and permission to push `origin/main`. Preserve user changes, keep iOS 17 / Swift 6, Vietnamese UI, checked whole-VND arithmetic and use GitHub Actions for all Apple-platform build/test verification. Never use SSH MCP. Follow `AGENTS.md`, `ROADMAP.md` and `FINANCIAL_RULES.md`.

The user also requested resuming after usage limits reset. A local heartbeat automation is active: `8b4d2f7b-7509-4604-a74e-117f1ef90d61` (every five hours, same chat). It should stop when all feasible work is complete and only external account/device steps remain. Do not create duplicate automations. Resume from this log and the current Git state after any interruption.

## Current checkpoint

**Exact resume state:** Phase 4–6 commits are pushed through `2e42c86d984ef4553288c0d84d80292fc92e8a45`. [Run #11](https://github.com/orinn989/DriverLedger/actions/runs/51535255691) is the Intel push run (Xcode job `159270886328`); [run #12](https://github.com/orinn989/DriverLedger/actions/runs/51535295059) manually requests ARM `macos-26` (Xcode job `159271023730`, still queued at last check). Both Linux jobs passed the 38-test suite. Inspect their Apple build/test results next. The local Git tree was clean after the code push; this checkpoint is a documentation-only update. No Phase 7 feature has been started yet.

CI helper usage: `python -X utf8 build/github_ci.py /actions/runs/<id>/jobs GET - build/jobs.json`; download a completed job log with `/actions/jobs/<id>/logs GET - build/log.txt`. `-X utf8` avoids Windows console encoding errors. POST payloads can be read from ignored files with `@build/dispatch.json`; this was used to dispatch ARM with `{"ref":"main","inputs":{"runner":"macos-26"}}`. Never print Git credentials. ARM may be queued due to pool availability; keep the Intel run until ARM actually starts rather than cancelling useful verification prematurely.

**Newest verified evidence:** run #10 completed. Linux and macOS Swift validation, Simulator build and **all 13 repository tests passed**, including actual save failure rollback and stored-report parity. The three UI tests failed with missing Settings toggle, accessibility snapshot timeouts and subsequent app termination/launch errors on Intel. Do not call the whole run green. Log: ignored `build/run10-ios.log`; screenshots artifact `17745594675`, xcresult artifact `17745549565`. Next run should use fail-fast UI tests (already added), preboot the Simulator (added), and try the existing `macos-26` ARM dispatch option to distinguish runner instability from app/UI issues. Keep investigating if it still fails.

Phase 6 local validation passes **38 tests** and all portable checks. Code includes schema v3, vehicles/archival, per-vehicle reports, atomic maintenance expenses, odometer checks, deadlines, real v1/v2 migration tests and a vehicle UI smoke test. New forms now retain UUIDs across save retries. Commit/push this work, inspect the next Apple run and only then close phase milestones. Phases 7–9 remain unimplemented; the scheduled continuation must keep working through them after usage reset.

**Resume priority:** run #10 (`51529291384`, Xcode job `159251502797`) is still running as of 07:18 UTC after a slow Intel Simulator test step. Wait for completion/timeout and download its log/artifacts; do not claim success without evidence. Local commits `7482ae6` (Phase 4) and `b037c05` (Phase 5) are ahead of origin. Push them after #10 returns. Phase 6 is implemented in the working tree with schema v3, vehicle/maintenance/deadline UI, domain validation and repository operations; finish checks/docs and commit it, then push the new HEAD for Apple verification. Local validation passes **38 portable tests** plus lint/parse/boundary type checks. New Apple migration/integration and vehicle UI tests are not verified yet.

The usage window was 89% consumed near 07:17 UTC; the active local heartbeat automation should resume this same task after reset. Preserve all current changes. Phase 7 (speech/maps/notifications/export/app lock), Phase 8 (backup/sync/reconciliation) and Phase 9 QA/release work still remain. No SSH MCP. Do not stop at Phase 2: the user explicitly authorized the full roadmap and pushes to origin/main.

**Latest (2026-12-24):** `a08f8bf` and all preceding commits are pushed. [Run #10](https://github.com/orinn989/DriverLedger/actions/runs/51529291384) is validating Phase 2 fixes plus Phase 3 CRUD; Linux validation and Simulator build passed, tests are still running. Run #9 had both UI tests pass and five real PNGs, but failed repository rollback-cache and floating-point parity checks. Do not claim a green Phase 2/3 until #10 (or a fix run) confirms it.

Phase 4 is committed locally as `7482ae6` (30 portable tests passed); it is waiting to push until run #10 finishes. Phase 5 is prepared in the working tree: seven cached calendar presets, bounded custom date ranges, complete prior-period comparison, platform/category breakdowns and checked chart grouping by day/week/month with year-specific labels. Its portable tests and documentation are being finalized. No additional SwiftData schema change is needed for Phase 5.

Latest local validation passes **35 portable tests**, Swift lint/parse and boundary type checks. Phase 5 is ready to commit. Next, finish Apple verification and begin Phase 6 with a new v3 schema reusing frozen v1/v2 entities; keep vehicle/maintenance/expiry links in separate tables so existing trip and transaction shapes stay frozen. Link vehicle expenses and maintenance costs to genuine independent transaction UUIDs to avoid double postings. Archive vehicles to preserve history. Device capabilities in Phase 7 must remain opt-in on invocation; CloudKit/signing/device-only steps need explicit external evidence later.

Phase 4 is now implemented locally: transaction CRUD/filtering, category management, dated partial trip payouts/commission events, cash/outstanding cards, fresh-context atomic repository operations, schema v2 and v1 disk-migration tests. The shared Xcode project includes all new files. Domain tests currently pass 29 cases (an additional incomplete-trip regression was just added). The finance UI test creates/deletes an independent expense and records a trip payment. Full Apple compile/test is still pending; commit this work after local checks and push after run #10 finishes, then inspect the new run. Do not discard these changes.

- Phase 1 baseline verified in CI runs #6–8 as recorded in ROADMAP.md.
- Phase 2 test/CI changes committed and pushed as `91bd349` (includes earlier local docs commit `63c7726`).
- Run #9: https://github.com/orinn989/DriverLedger/actions/runs/51525623789
- Linux job found a Swift formatting error on ReportsView's new accessibility modifier. Fixed locally; wait for the first Simulator run before pushing the fix to avoid cancelling its test evidence.
- Added four repository tests (transaction upsert, duplicate transaction batch preservation, actual read-only-store save failure/rollback, invalid transaction rows). Added persisted UI test with a Debug-only UUID-scoped disk fixture, app relaunch, report/dashboard profit parity. Added Linux CI and standalone PNG export.
- Windows has no Swift/Xcode. `scripts/validate_swift.sh` was invoked locally and reports the missing toolchain. Bash syntax, workflow YAML, Xcode source references, deployment/language settings and `git diff --check` passed.
- Installed Swift 6.2.3 into WSL at `/home/docong/.local/share/driverledger-swift`. Ubuntu 26 needed development dependencies plus Noble libxml2/ICU extracted into `/home/docong/.local/share/driverledger-swift-compat`. Ignored `build/validate_local.sh` sets PATH/LD_LIBRARY_PATH, formats and runs validation. Local validation now passes all checks and **21 portable tests**.
- `e50d9a6` commits the ReportsView formatter fix and `.gitattributes` LF rules; it is not pushed yet while run #9 finishes (prior baseline took about eleven minutes in the test step).
- Phase 3 implementation is prepared in the working tree/index: TripDraft/VND input parsing, Vietnamese search/filter/sort, async trip save/delete, prospective aggregate-overflow rejection, CRUD forms/detail actions on dashboard and trips, demo write guard, new portable/integration/UI tests. New source files and shared Xcode references are present. Complete CI verification before claiming Phase 3 finished.
- GitHub API helper at ignored `build/github_ci.py` uses Git credential manager in memory. It strips Authorization on redirects to non-GitHub hosts. Never print credentials. Use it to inspect runs/jobs, download logs and artifacts. This helper is local only, not a project dependency.

## Remaining sequence

Latest discovery: run #9 completed with both UI tests passing and five PNGs exported (artifact `17744871817`, downloaded to `build/run9-screenshots/`). The repository failure test exposed a real context-cache bug: disk data stayed intact but `rollback()` did not clear all registered trip mutations after the read-only save error. Fix: use fresh, explicitly non-autosaving contexts for each operation and discard them on return/failure. Report parity also exposed different floating-point distance sums from unspecified fetch order; aggregate trips in UUID order. These fixes and a deterministic-order test are being committed for the next run.

Important: the UI tests on the Intel runner took 134s and 272s, so the new XCTest timeout must be 600s default / 900s maximum, with a 45-minute job cap. Do not use the initial 180s value.

Phase 4 preparation is uncommitted in the working tree: domain settlement/category/payment types and tests, expanded `LedgerSnapshot`, financial repository operations, `LedgerSchemaV2.swift`, and an updated migration plan/store factory. The v2 Xcode references, migration/integration tests and financial UI still need implementation. A staged adapter blob contains only the operation-context fix against the Phase 3 HEAD; preserve the additional working-tree finance changes when committing it. Local domain validation passed 26 tests before the deterministic-order regression was added.

1. Finish Phase 2: resolve CI failures, inspect real exported PNGs, update roadmap with green evidence and commit/push.
2. Phase 3: async trip CRUD, detail, validation, filtering/sorting, demo isolation and UI/integration tests.
3. Phase 4: transaction CRUD, user categories, explicit commission settlement and linked cash postings, checked financial tests; introduce a new versioned schema with a real v1 migration fixture.
4. Phase 5: persisted dashboard, expanded report periods, analytics and reconciliation checks.
5. Phase 6: vehicles, maintenance/expenses and expiry management with tested persistence/migration.
6. Phase 7: Vietnamese speech, maps, requested notifications, exports, optional device authentication; request device permissions only on feature invocation.
7. Phase 8: portable backups and local-first sync/reconciliation; CloudKit account/capability setup must be documented and cannot be certified without a registered Apple team and devices.
8. Phase 9: automated accessibility/appearance/performance QA, release configuration and documentation. Real-iPhone QA, release signing and store publication require user hardware/account access; report these as unverified instead of claiming completion.

Keep this file current at each verified milestone and before a usage-limit interruption. Do not mark a phase complete solely because code exists. Record validation evidence and external blockers accurately.
