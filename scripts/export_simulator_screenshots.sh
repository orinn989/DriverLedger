#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
results="${RESULT_BUNDLE_PATH:?Set RESULT_BUNDLE_PATH to an XCTest .xcresult bundle}"
output="${SCREENSHOT_OUTPUT_PATH:-build/screenshots}"

if [[ ! -d "$results" ]]; then
    echo "XCTest result bundle not found: $results" >&2
    exit 1
fi

# Export retained attachments from passing as well as failing tests. The manifest maps
# UUID-based filenames to attachment names such as persisted-dashboard and demo-dashboard.
xcrun xcresulttool export attachments --path "$results" --output-path "$output"
png_count="$(find "$output" -type f -iname '*.png' | wc -l | tr -d ' ')"
if [[ "$png_count" == 0 ]]; then
    echo "No Simulator PNG screenshots were exported from $results" >&2
    exit 1
fi
echo "Exported $png_count Simulator PNG screenshots to $output"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    echo "Simulator screenshots: $png_count PNG files in the **ios-simulator-screenshots** artifact. See manifest.json for test and attachment names." >> "$GITHUB_STEP_SUMMARY"
fi
