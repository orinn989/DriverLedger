# DriverLedger work log

## Authorized scope and constraints

The user authorized autonomous completion of the entire Phase 1–9 roadmap, commits for completed work and pushes to `origin/main`. Preserve user changes; keep iOS 17, Swift 6, Vietnamese UI, checked nonnegative Int64 VND and half-open financial periods. Read `AGENTS.md`, `ROADMAP.md`, and `FINANCIAL_RULES.md`. Use GitHub Actions for Apple builds/tests. Never use SSH MCP or log credentials/personal ledger data.

## Current checkpoint — 2026-12-24, resumed at 17:54 ICT

User's final delivery goal: their own iPhone through **Sideloadly**, with no iCloud/CloudKit or paid Apple Developer account. Deliver an actual unsigned iPhoneOS Release IPA from GitHub Actions and download it locally; do not stop because there is no Apple team. Apple ID signing/install happens privately in Sideloadly on their computer. iOS 17 / Swift 6 stay fixed. Cloud stays disabled and its Settings link is hidden. Paid/App Store distribution is outside scope.

`b8a1335` pushed the dedicated `.github/workflows/ios-ipa.yml`, `scripts/build_ios.sh unsigned-ipa`, packaging helper/metadata/checksum, 3 passing Python packaging tests and Vietnamese SIDELOADLY.md. Swift validation passes all 48 portable tests; Bash syntax passes. IPA workflow #1 (`51585077546`, macos-15 job `159436371309`) was still queued at 19:40 ICT; **no actual IPA exists yet**. A subsequent source push triggers a newer IPA workflow, superseding that queued run. Query `/actions/workflows/ios-ipa.yml/runs?per_page=3`, inspect jobs/logs, fix archive/package failures, download successful `DriveLedger-unsigned-iPhone` artifact via build/github_ci.py, extract under build/, check plist/platform/checksum and return the actual .ipa file link. Keep credentials out of CI.

CI #21 (`51583258328`, job `159430296662`) on 4ec095e passed Debug/Release, all 27 hosted tests and all five business UI flows. Settings light/dark largest-text audits passed; dashboard light/dark still failed contrast in the tab-bar region. PNGs are downloaded to `build/run21-screenshots`. Text/icon colors are already black/white and readable, but dashboard's translucent tab background still trips the audit. Prepared follow-up changes UITabBarAppearance to opaque and explicitly sets visible tab backgrounds on all five SwiftUI tabs. This follow-up passes all 48 local Swift tests/lint/parse/boundary type checks. Commit/push, verify full UI audits without suppression, and inspect all four largest-text PNGs. #22 (`51585077602`) was queued on b8a1335; follow-up pushes supersede default macos-26 runs. Use the macos-15 manual option if default queue is slow, but determine runner labels from API metadata rather than run-number order.

At 19:40 ICT usage reached 96%, reset at **22:53:52 ICT on 2026-12-24**. Existing heartbeat 8b4d2f7b-7509-4604-a74e-117f1ef90d61 is ACTIVE every 15 minutes on this thread. Update its prompt for the Sideloadly goal, keep it active if quota prevents further work, and resume after reset. Preserve repo changes; avoid simultaneous editors. The remaining required delivery is successful IPA + green current Apple QA + commits/push/evidence docs. Actual iPhone installation/permission/VoiceOver acceptance needs the user's device; do not claim it was performed.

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
