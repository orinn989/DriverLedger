# DriverLedger work log

## Active checkpoint — 2026-12-24

The user replaced the native iOS/Sideloadly delivery with a phone-friendly web/PWA, automated by GitHub Actions and hosted on GitHub Pages. Commits and pushes to origin/main are authorized. No VPS is needed. Never use SSH MCP. Preserve native code, iOS 17 / Swift 6, credentials and user changes.

Implemented under web/: React/TypeScript, exact checked Int64 VND, Vietnam calendar intervals, IndexedDB with compare-and-swap revisions and atomic restore/recovery, explicit read-only demo, trip/transaction/category/payment/vehicle/maintenance/deadline CRUD, reports, CSV and JSON backups. Browser permissions are invoked explicitly; reminders are in-app and no closed-app scheduled notification is promised. Data stays in the browser, with no account, cloud backend or cross-device sync.

Local verification: 26 domain/storage tests passed; TypeScript and production build passed. All 22 Playwright cases passed on phone WebKit and desktop Chromium at the production /DriverLedger/ base. Includes relaunch persistence, partial payment, maintenance/archive, restore/recovery, demo isolation, stale-tab protection, offline reload/write, axe WCAG A/AA, light/dark PNGs and 200% text. Fixed static-asset Vary: Origin cache misses and large-font segmented controls exposed by those tests. Real iPhone home-screen install/VoiceOver still needs the user's device; WebKit emulation is not physical-device evidence.

Repository is public: orinn989/DriverLedger. Expected URL: https://orinn989.github.io/DriverLedger/. Added .github/workflows/web.yml to test before deployment and export browser QA artifacts; native CI filters avoid Apple builds for web-only pushes. GitHub Pages workflow source is enabled (HTTPS enforced). **Pending:** commit/push, inspect green Actions deployment and verify actual public URL/offline behavior. Do not describe the site as published until those checks succeed.

## Resume and tools

- Existing heartbeat 8b4d2f7b-7509-4604-a74e-117f1ef90d61 targets this thread every 15 minutes. It now follows the web/GitHub Pages goal; do not create a duplicate or allow simultaneous editors. Stop it once feasible web delivery is complete. If quota prevents work, leave a concrete checkpoint and resume after reset.
- Ignored build/github_ci.py uses Git credentials in memory, strips authorization on external redirects and never prints tokens. Example: `python -X utf8 build/github_ci.py /actions/workflows/web.yml/runs?per_page=3 GET - build/web-runs.json`.
- Web browser QA outputs: web/test-results/ and web/playwright-report/, ignored by Git. CI exports them as web-browser-qa. Never commit personal ledger data, generated build output or credentials.
- Node 24/npm are available on Windows. Playwright Chromium/WebKit are installed. No Swift source changed during the web conversion, so native checks are not a gate for this delivery.

## Historical native target

HEAD before web conversion: b1bf9b7. Native source and all native workflows/docs remain available. The unsigned IPA was built and downloaded under ignored build/sideloadly/; native business UI cases passed, but some native contrast audits still failed. The user canceled native delivery in favor of the web; do not restart IPA, signing or Apple QA work for the active goal. Native roadmap entries below the active web scope are historical, not a claim of completed native Phase 1–9 acceptance.
