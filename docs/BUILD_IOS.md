# Build and signing

Use macOS, Xcode 16 or newer, and an installed iOS Simulator runtime. The deployment target is iOS 17. The checked-in project includes a shared **DriveLedger** scheme, an app target, a local Swift package reference, and a UI test target.

```bash
xcodebuild -version
xcrun simctl list devices available
scripts/build_ios.sh simulator
scripts/test_ios.sh
```

The scripts use a generic simulator build destination and select an available iPhone for tests. Override the test selection with `IOS_DESTINATION='platform=iOS Simulator,id=<UDID>'`. Derived data defaults to `DerivedData/`. Test results go under `build/test-results/`. Simulator jobs run without signing credentials.

## GitHub Actions

Pushes to `main`, pull requests, and manual dispatch run [iOS CI](../.github/workflows/ios-ci.yml). A Linux job runs `scripts/validate_swift.sh` in the Swift 6.2.3 Ubuntu 24.04 container. The macOS job defaults to ARM `macos-26` and offers `macos-26-intel` and `macos-15` for comparison. It validates Swift, builds Debug and Release for iOS Simulator, runs repository and UI tests, and uploads `ios-test-results` plus `ios-simulator-screenshots` containing real PNG attachments and their manifest. Screenshot export runs after tests, including failed tests, and requires at least one PNG. Download either artifact from the workflow run's summary. A green build step establishes compilation for that configuration; test results are separate. [GitHub-hosted runner labels](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

To reproduce the unsigned Release compilation: `IOS_CONFIGURATION=Release scripts/build_ios.sh simulator`. This does not replace the signed device/archive checks in [Release QA](RELEASE_QA.md).

## Simulator Browser

CI saves `DriveLedger-Repository.xcresult` and `DriveLedger-UI.xcresult` separately. Repository/migration verification runs first; UI automation runs after it even when repository assertions fail, preserving independent diagnostics. PNGs come from the UI result bundle.

On a Mac with Codex's [Build iOS Apps plugin](https://github.com/openai/plugins/tree/main/plugins/build-ios-apps), build the app, choose an available iPhone Simulator UDID, and run the following from the project root. Boot the selected simulator if it is shut down.

```bash
SIM='<simulator-udid>'
xcrun simctl bootstatus "$SIM" -b
xcrun simctl install "$SIM" DerivedData/Build/Products/Debug-iphonesimulator/DriveLedger.app
xcrun simctl launch "$SIM" com.driveledger.app
cleanup_serve_sim() {
    npx --yes serve-sim@latest --kill "$SIM" >/dev/null 2>&1 || true
}
trap cleanup_serve_sim EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
cleanup_serve_sim
npx --yes serve-sim@latest "$SIM"
```

Open the exact URL printed by the helper in the Codex in-app browser and verify the simulator frame. End the terminal when finished to clean up the mirror for that UDID. Use Xcode Canvas for the app-target SwiftUI previews. The plugin's hot-reload preview host expects an importable Swift package containing the preview declarations. The hosted CI workflow provides test artifacts for review after a runner exits.

## Signed archive and export

For the user's personal iPhone, use the unsigned device artifact from **iPhone IPA for Sideloadly**. It needs no paid Apple Developer team or CI signing secrets. See [Sideloadly installation](SIDELOADLY.md). `scripts/build_ios.sh unsigned-ipa` builds a Release iPhoneOS archive and packages `build/ipa/DriveLedger-unsigned.ipa`; a Simulator app cannot be installed this way. The workflow uploads the IPA, version metadata and checksum separately from Simulator test artifacts.

The signed archive/export commands below are optional future distribution paths and are not required for the personal Sideloadly build.

Choose a registered bundle ID, sign in to Xcode with the corresponding Apple Developer team, and configure automatic signing for that ID. The repository uses `com.driveledger.app` for simulator development.

```bash
DEVELOPMENT_TEAM='<team-id>' BUNDLE_IDENTIFIER='<registered-bundle-id>' \
  scripts/build_ios.sh archive -allowProvisioningUpdates
EXPORT_OPTIONS_PLIST='/absolute/path/to/ExportOptions.plist' \
  scripts/build_ios.sh export
```

Generate the export options plist through Xcode Organizer for the intended distribution method. Keep provisioning material and credentials in the team's signing infrastructure. The archive defaults to `build/DriveLedger.xcarchive` and export defaults to `build/export`. The commands produce local artifacts. Distribution requires separate App Store Connect setup and approval. [Apple's Xcode command-line guidance](https://developer.apple.com/library/archive/technotes/tn2339/_index.html)
