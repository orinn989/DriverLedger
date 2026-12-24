# DriverLedger work log

## Authorized scope and constraints

The user authorized autonomous completion of the entire Phase 1–9 roadmap, commits for completed work and pushes to `origin/main`. Preserve user changes; keep iOS 17, Swift 6, Vietnamese UI, checked nonnegative Int64 VND and half-open financial periods. Read `AGENTS.md`, `ROADMAP.md`, and `FINANCIAL_RULES.md`. Use GitHub Actions for Apple builds/tests. Never use SSH MCP or log credentials/personal ledger data.

## Current checkpoint — 2026-12-24, resumed at 17:54 ICT

Latest pushed code: `165d6ea`. Run #19 (`51579284453`, macos-15 job `159417016656`, Xcode 16.4 / Swift 6.1.2) passed Linux/macOS validation (48 domain tests), Debug and Release Simulator builds, and **all 27 hosted tests** (20 repository/migration + 3 atomic restore + 4 capability boundaries). UI demo, persisted dashboard/report parity including relaunch, transaction/payment, trip CRUD and vehicle relaunch all passed. The only failure among six UI cases was largest-text contrast: the exported element crop points to the native tab bar's faint unselected text/icons. Ten PNGs are downloaded in `build/run19-screenshots`; the light largest-text dashboard was inspected. No dark/Settings audit pass yet.

Prepared follow-up sets opaque adaptive tab labels/icons and readable secondary text, including Settings headers/footer. The single multi-screen audit is split into four independent light/dark dashboard/Settings cases so a failure no longer prevents the other captures. Keep all contrast/description/trait checks unsuppressed. Validate, commit, push and rerun full CI, preserving test results.

Correct runner mapping: #16 was manual macos-15 and exposed MKLocalSearch.Response's SDK Sendable gap; #17 was push macos-26 and compiled the app before the next push cancelled it. #18's queued macos-26 job was cancelled; #19 is the complete current Apple evidence and failed only the contrast audit. The scoped @preconcurrency MapKit bridge in 165d6ea built successfully in #19. User has no Apple Developer team: iCloud stays disabled, with future configuration documented. Physical iOS 17/native delivery/auth, Instruments, signing and two-device CloudKit are external.

- Phase 1 baseline passed runs #6–8. Phase 2–6 implementation is pushed through `2e42c86`; documentation-only commit `7765c71` was local when this session resumed.
- Run #9 passed both demo/persisted UI tests and exported 5 real Simulator PNGs. It exposed a failed-save context-cache leak and non-deterministic floating-point distance sums.
- `a08f8bf` fixed persistence with disposable non-autosaving contexts and deterministic UUID aggregation. Run #10 passed Linux/macOS Swift validation, Simulator build, and all 13 repository tests, including both regressions. UI tests failed with Settings lookup, snapshot/termination/launch timeouts on Intel; the overall run was not green.
- Runs #11 (`51535255691`) and #12 ARM (`51535295059`) both passed Linux (38 tests) but failed Apple compilation: `NavigationLink(_:systemImage:destination:)` calls were not valid for the selected SDK. This resume fixes all four calls with destination/Label closures; no deployment target change is needed.
- Phase 3: trip CRUD/detail/search/filter/sort and demo write guard. Phase 4: transaction CRUD, categories, partial trip payouts, commission settlement, separate cash/profit reports, schema v2. Phase 5: seven calendar presets, custom ranges, comparisons, platform/category analytics and checked day/week/month chart groups. Phase 6: vehicles, archival, trip/expense links, atomic maintenance costs, odometers/deadlines and schema v3. These features still need a successful current Apple build/test run.
- Phase 7/8 implementation is prepared locally; Apple verification is pending. Phase 9 automated QA is prepared. The user confirmed no Apple Developer team: complete local functionality, prepare iCloud for later, and leave actual signing/account/device checks accurately pending.

## Scheduling correction

Local heartbeat `8b4d2f7b-7509-4604-a74e-117f1ef90d61` targets this chat. It was created at 13:22 with a five-hour interval, so its next check was around 18:22, not the usage reset at 17:44. The user returned at 17:54 and correctly challenged the delay. The interval was changed through the automation tool to **15 minutes**, ACTIVE, and confirmed in automation.toml. Do not create a duplicate. It checks availability and resumes; device-only scheduling requires the host/app to be available. Stop it only when all feasible work is done and only external device/account steps remain.

## Validation and local tooling

- WSL Swift 6.2.3: `/home/docong/.local/share/driverledger-swift`.
- Ubuntu 26 compatibility libraries: `/home/docong/.local/share/driverledger-swift-compat`.
- Ignored `build/validate_local.sh` sets PATH/LD_LIBRARY_PATH, formats and runs `scripts/validate_swift.sh`; the current 48 portable tests, lint/parse and boundary type checks pass.
- `.gitattributes` enforces LF for Swift/Bash/YAML/project/docs. Apple build and tests use the shared Xcode project and CI; maintain all new app source references.
- Simulator tests are serial, preboot the chosen device and have 600s default / 900s maximum test allowances. UI tests now stop on the first failed assertion. The CI job cap is 60 minutes.
- Ignored `build/github_ci.py` uses Git credential manager in memory and strips Authorization on external redirects. Never print credentials. Use `python -X utf8` on Windows.
- Example: `python -X utf8 build/github_ci.py /actions/runs/<id>/jobs GET - build/jobs.json`.
- Completed logs: `/actions/jobs/<id>/logs GET - build/log.txt`.
- POST payloads may use `@build/dispatch.json`, e.g. `{"ref":"main","inputs":{"runner":"macos-26"}}` to dispatch the ARM option. Do not cancel an Intel run while ARM is merely queued.
- Run #10 log: `build/run10-ios.log`. Runs #11/#12 compile logs: `build/run11-ios.log`, `build/run12-ios.log`.
- Real PNGs from #9: `build/run9-screenshots/`; manifest maps filenames to named test captures. New results must be inspected instead of treating code presence as verification.

## Remaining work

1. Fix and verify current Apple compile/UI failures, including schema v1/v2 migration and current Phase 6 tests. Update the roadmap with actual green evidence.
2. Verify Phase 7 native capabilities on CI; actual speech/location/notifications/authentication require device QA. Permissions occur only on invocation.
3. Verify Phase 8 backup/restore hosted tests and optional CloudKit compilation. Default has no iCloud container/entitlement; follow BACKUP_AND_SYNC.md once an Apple team is available. Never invent successful cloud-sync evidence.
4. Phase 9: automated accessibility/appearance/performance QA, release configuration and requested assets. Real-iPhone testing and signed release/store steps need the user's hardware/account access and remain unverified until actually run.

Keep this log concise and current. Commit verified work items, preserve uncommitted changes, and report external blockers accurately.
