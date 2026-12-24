# Working in DriveLedger

- Active delivery is the web/PWA in `web/`, now also deployed to the user's Hardcore VPS at easyhouse.site. GitHub Pages remains the verified publishing channel and fallback. The user explicitly authorized SSH MCP for `wcsmp-hardcore` for this deployment on 2026-12-25. Follow `web/AGENTS.md` for that subtree. Preserve native source and its iOS 17/Swift 6 configuration; web-only changes require web checks, not Apple builds.
- Follow the active phase in `docs/ROADMAP.md` and preserve user changes. Inspect Git status before editing. Commit each completed, verified work item as the user has requested. Push only when explicitly requested. Use the repository GitHub Actions iOS CI for Apple-platform build and test verification; do not use SSH MCP outside the explicitly authorized Hardcore web deployment.
- Keep the minimum deployment target at iOS 17 and use Swift 6. Discuss any deployment target change before applying it.
- Keep business logic in `Sources/DriveLedgerDomain` and Apple framework integrations in `DriveLedger`. Inject repository implementations at the app boundary. Use async APIs at I/O boundaries.
- Use nonnegative Int64 VND line items and checked arithmetic. Count only completed trips and use half-open report intervals. Read `docs/FINANCIAL_RULES.md` before changing aggregation or introducing ledger postings.
- Write user-facing text in Vietnamese and use Vietnamese locale for amounts and dates. Design for Dynamic Type, VoiceOver, and both appearance modes.
- Keep sample records scoped to previews, tests, and the labeled demo mode. Use real data for live flows as persistence becomes available. Request access to device capabilities when a user invokes the relevant feature.
- Run `scripts/validate_swift.sh` after Swift changes. On macOS, also run `scripts/build_ios.sh` and `scripts/test_ios.sh`. Record which checks ran and which require an Apple platform.
- Keep credentials, signing materials, and personal ledger data out of Git and application logs.
- Update the shared Xcode project and the relevant docs alongside structural or behavioral changes.
