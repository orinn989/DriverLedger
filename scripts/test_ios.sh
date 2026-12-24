#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]] || ! command -v xcodebuild >/dev/null; then
    echo "iOS simulator tests require macOS with Xcode 16 or newer. Use .github/workflows/ios-ci.yml." >&2
    exit 1
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."
destination="${IOS_DESTINATION:-}"
if [[ -z "$destination" ]]; then
    simulator_id="$(xcrun simctl list devices available --json | python3 -c '
import json
import sys

devices = json.load(sys.stdin)["devices"]
runtimes = sorted(
    (runtime for runtime in devices if ".SimRuntime.iOS-" in runtime),
    key=lambda runtime: tuple(map(int, runtime.rsplit("iOS-", 1)[1].split("-"))),
    reverse=True,
)
for runtime in runtimes:
    iphones = [device for device in devices[runtime]
               if device["isAvailable"] and device["name"].startswith("iPhone")]
    if iphones:
        print(iphones[0]["udid"])
        break
else:
    sys.exit("No available iPhone Simulator. Install an iOS runtime in Xcode, or set IOS_DESTINATION.")
')"
    destination="platform=iOS Simulator,id=$simulator_id"
    # Complete the cold boot before XCTest launches its automation session.
    xcrun simctl boot "$simulator_id" 2>/dev/null || true
    xcrun simctl bootstatus "$simulator_id" -b
fi

results="${RESULT_BUNDLE_PATH:-build/test-results/DriveLedger-$(date +%Y%m%d-%H%M%S)-$$.xcresult}"
mkdir -p "$(dirname "$results")"
echo "Testing on $destination"
xcodebuild -project DriveLedger.xcodeproj -scheme DriveLedger -configuration Debug \
    -destination "$destination" -destination-timeout 120 -derivedDataPath "${DERIVED_DATA_PATH:-DerivedData}" \
    -resultBundlePath "$results" -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 600 \
    -maximum-test-execution-time-allowance 900 CODE_SIGNING_ALLOWED=NO test "$@"
