# DriverLedger work log

## Completed web delivery — 2026-12-24

The user replaced the native iOS/Sideloadly delivery with a phone-friendly web/PWA, automated by GitHub Actions and hosted on GitHub Pages. Commits and pushes to origin/main are authorized. No VPS is needed. Never use SSH MCP. Preserve native code, iOS 17 / Swift 6, credentials and user changes.

Implemented under web/: React/TypeScript, exact checked Int64 VND, Vietnam calendar intervals, IndexedDB with compare-and-swap revisions and atomic restore/recovery, explicit read-only demo, trip/transaction/category/payment/vehicle/maintenance/deadline CRUD, reports, CSV and JSON backups. Browser permissions are invoked explicitly; reminders are in-app and no closed-app scheduled notification is promised. Data stays in the browser, with no account, cloud backend or cross-device sync.

Local verification: 26 domain/storage tests passed; TypeScript and production build passed. All 22 Playwright cases passed on phone WebKit and desktop Chromium at the production /DriverLedger/ base. Includes relaunch persistence, partial payment, maintenance/archive, restore/recovery, demo isolation, stale-tab protection, offline reload/write, axe WCAG A/AA, light/dark PNGs and 200% text. Fixed static-asset Vary: Origin cache misses and large-font segmented controls exposed by those tests. Real iPhone home-screen install/VoiceOver still needs the user's device; WebKit emulation is not physical-device evidence.

Published and verified: https://orinn989.github.io/DriverLedger/ (HTTPS, public repository). Implementation commit `efaf185` is pushed to origin/main. [Web PWA run #1](https://github.com/orinn989/DriverLedger/actions/runs/51628168400) completed successfully: 26 unit/storage tests, 22 browser tests, production build and Pages deployment. Artifact web-browser-qa contains 10 PNG screenshots plus the HTML report; downloaded to ignored build/web-browser-qa-run1.zip. Reviewed actual CI phone dark screenshot. Public-origin smoke checks on WebKit and Chromium both returned HTTP 200, validated the /DriverLedger/ manifest, saved a synthetic trip, retained it after reload, worked offline and raised no page errors. Evidence screenshots are in ignored build/web-public-*.png. No personal records were uploaded. Native CI filters avoid Apple builds on web-only changes.

## Resume and tools

- The quota-resume heartbeat 8b4d2f7b-7509-4604-a74e-117f1ef90d61 is no longer needed after successful delivery and is being stopped. Future work should begin from this completed checkpoint; do not restart native work or create another heartbeat without a new request.
- Ignored build/github_ci.py uses Git credentials in memory, strips authorization on external redirects and never prints tokens. Example: `python -X utf8 build/github_ci.py /actions/workflows/web.yml/runs?per_page=3 GET - build/web-runs.json`.
- Web browser QA outputs: web/test-results/ and web/playwright-report/, ignored by Git. CI exports them as web-browser-qa. Never commit personal ledger data, generated build output or credentials.
- Node 24/npm are available on Windows. Playwright Chromium/WebKit are installed. No Swift source changed during the web conversion, so native checks are not a gate for this delivery.

## Historical native target

HEAD before web conversion: b1bf9b7. Native source and all native workflows/docs remain available. The unsigned IPA was built and downloaded under ignored build/sideloadly/; native business UI cases passed, but some native contrast audits still failed. The user canceled native delivery in favor of the web; do not restart IPA, signing or Apple QA work for the active goal. Native roadmap entries below the active web scope are historical, not a claim of completed native Phase 1–9 acceptance.
