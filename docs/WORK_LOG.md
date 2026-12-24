# DriverLedger work log

## Completed VPS delivery — 2026-12-25

The user explicitly requested deployment to the existing Hardcore VPS and then authorized SSH MCP for `wcsmp-hardcore`. They chose `easyhouse.site`. Local SSH authentication failed, so the authorized MCP connection is used. Do not use the proxy/SMP hosts. Preserve Minecraft/wallet services, native iOS 17/Swift 6 and browser-local data.

`db66ac4` is pushed to origin/main. [Web PWA run #2](https://github.com/orinn989/DriverLedger/actions/runs/51631209745) succeeded: 26 domain/storage tests, 22 WebKit/Chromium browser tests and six Linux atomic updater tests, build and Pages deployment. The six updater tests also passed directly on Hardcore. Windows cannot create the required test symlinks without elevated privileges; no Windows symlink-test success is claimed.

Installed Caddy from Ubuntu packages, preserved `/etc/caddy/Caddyfile.before-driverledger`, opened only new web TCP 80/443 rules and configured `/srv/driverledger`. Dedicated nologin user `driverledger` runs the sandboxed `driverledger-update.service` via a two-minute timer. It polls the public HTTPS Pages deployment manifest, bounds paths/size, validates each SHA-256, preserves the previous version and switches symlinks atomically. No SSH key, GitHub token, private key or ledger data is stored in the project or updater. Current release is `cc01ad03dcb391d9200fe1a3efab3540d86b0f6fa5fab391001948ad41fe4d4d`. First install and no-change runs succeeded under the actual systemd service. Caddy and existing Minecraft JVM/wallet services stayed active.

**Working VPS URL:** https://driverledger.160-191-55-253.sslip.io/DriverLedger/. Public certificate validates. Independent public-origin WebKit-phone and Chromium smoke checks returned HTTP 200, verified manifest scope, persisted a synthetic trip across reload, worked offline and reported no page errors. Evidence: ignored build/web-vps-*.png. These are browser checks, not physical-iPhone acceptance.

**Custom domain completed at 00:21 ICT:** The user corrected Tenten registrar delegation. Google and Cloudflare resolve easyhouse.site to 160.191.55.253 and NS to ns-a1/ns-a2/ns-a3.tenten.vn. Initial DNS failures caused a temporary Let’s Encrypt validation cooldown; waited past the specified retry-after (00:20:11 ICT), installed the validated final Caddyfile using the explicit Let’s Encrypt issuer and reloaded Caddy. Certificate issuance succeeded. https://easyhouse.site/DriverLedger/ returns HTTP 200 with normal certificate validation. Public WebKit-phone and Chromium smoke checks both verified HTTP-root redirection to the HTTPS app, manifest scope, durable synthetic-trip save/reload and offline reload, with no page errors. Evidence: ignored build/web-domain-*.png. No personal data was uploaded.

[Web PWA run #3](https://github.com/orinn989/DriverLedger/actions/runs/51632397961) at `7abc6f0` passed all 54 tests, build and Pages deployment. Caddy and the updater timer are active; the service's actual first-install and no-change executions succeeded. Main URL is **https://easyhouse.site/DriverLedger/**. All feasible hosting work is complete; real-iPhone home-screen/VoiceOver acceptance still needs the user's device. No follow-up automation is needed.

Brave's Tenten DNS records were read and the separate domain management tab opened via CUA; captures then failed, so no registrar changes were submitted by the agent. The user completed delegation manually. CUA activity is closed.

Moving from Pages or the temporary hostname to easyhouse.site requires JSON export/import because IndexedDB is per origin. VPS hosts static app files only. See docs/VPS.md. No quota heartbeat is active; the earlier heartbeat was deleted after Pages delivery. Hosting is complete and requires no new schedule.

## Completed GitHub Pages delivery — 2026-12-24

The user replaced the native iOS/Sideloadly delivery with a phone-friendly web/PWA, automated by GitHub Actions and hosted on GitHub Pages. Commits and pushes to origin/main are authorized. The initial delivery used no VPS; the current VPS authorization is recorded above. Preserve native code, iOS 17 / Swift 6, credentials and user changes.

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
