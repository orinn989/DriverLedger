# Release QA and remaining device checks

The app keeps iOS 17 and Swift 6. The user wants installation on their own phone using Sideloadly, has no iCloud/CloudKit or paid Apple Developer account, and does not require App Store distribution. The separate IPA workflow archives Release for iPhoneOS and packages an unsigned IPA for local re-signing; see [SIDELOADLY.md](SIDELOADLY.md). A Release Simulator build remains a separate compilation check and cannot be installed on a phone.

## Automated evidence

- Portable tests cover financial rules, input validation, payments/categories, date boundaries, vehicles, exports, backup and conflict reconciliation. A 10,000-trip dataset verifies cancelled-trip exclusion, exact totals, bounded weekly chart buckets, full backup round-trip and idempotent merge. Its wall time is a functional scale check, not a device frame-rate or battery benchmark.
- SwiftData tests use real temporary disk stores, old-schema migrations, failed saves, reopening and stale restore rejection.
- UI tests exercise demo isolation, persisted parity/relaunch, trip/transaction/payment/vehicle flows. The largest accessibility text size is explicitly injected only into UUID-scoped Debug UI tests. Light/dark dashboard and Settings PNGs are retained, and contrast/description/trait audits run without suppressing findings. Audit results and screenshots must be inspected from a completed CI run before claiming a pass.
- CI separately compiles Debug and Release for Simulator. The default runner is ARM `macos-26`; Intel remains available for comparison because older UI runs experienced long snapshot/launch failures. A passing build alone does not prove UI tests passed.

## Code review and performance scope

Presentation preparation runs on a dedicated actor, including reusable current/prior reports and deterministic display ordering. List queries and selected report computation run once per body evaluation; CSV preparation runs away from the main actor. These remove identifiable duplicate work. No Instruments trace or physical-device performance improvement has been measured. Profile cold/warm launch, scrolling a 10,000-trip ledger, date-range changes and repeated editor presentation on a real iOS 17 device using Release. Record device, OS, peak memory, hangs and frame behavior before making performance claims.

## Physical-device acceptance

| Area | Required check | State |
| --- | --- | --- |
| Minimum OS | Install and operate on iOS 17; launch, edit, kill/reopen and upgrade existing store | Pending hardware |
| Accessibility | VoiceOver order/labels/actions on every editor; all text sizes, Increase Contrast, Reduce Motion, light/dark | Simulator audits prepared; hardware pending |
| Data durability | Airplane mode edits, crash/relaunch, valid/invalid import, stale preview, export recovery file | Automated coverage plus device acceptance pending |
| Native capabilities | Speech permission denial/interruption, map search and location denial, notification opt-in/edit/delete, auth cancel/background lock | See DEVICE_FEATURES.md; pending hardware |
| CloudKit | Two-device offline/concurrent/account-switch tests after enabling registered container | Deferred per user; see BACKUP_AND_SYNC.md |
| Personal installation | Unsigned iPhoneOS IPA from Actions, re-sign/install/refresh locally with Sideloadly | IPA CI prepared; actual phone installation pending |
| Store distribution | Paid team, signed distribution, metadata and privacy declarations | Outside the user's personal-install scope |

The privacy manifest declares app-scoped UserDefaults use and no tracking. Review App Store privacy answers against the final speech/Maps/iCloud configuration and actual transmission behavior before submission. Simulator PNGs are test artifacts; choose and capture production store screenshots only after successful visual review. Never include personal ledgers in screenshots or CI fixtures.
