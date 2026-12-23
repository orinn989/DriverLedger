#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if ! command -v swift >/dev/null || ! command -v swiftc >/dev/null; then
    echo "Swift 6 and swiftc are required. Install them from https://www.swift.org/install/." >&2
    exit 1
fi

swift --version
if ! swift format --version >/dev/null 2>&1; then
    echo "swift-format is required. Install the Swift 6 toolchain with swift-format on PATH." >&2
    exit 1
fi

echo "Checking Swift formatting and lint rules"
swift format lint --strict --recursive Package.swift Sources Tests DriveLedger DriveLedgerTests DriveLedgerUITests

echo "Parsing app and iOS test source with Debug code enabled"
sources=()
while IFS= read -r -d '' source; do
    sources+=("$source")
done < <(find DriveLedger DriveLedgerTests DriveLedgerUITests -name '*.swift' -print0)
swiftc -frontend -parse -D DEBUG -swift-version 6 "${sources[@]}"

echo "Building the domain package and running XCTest"
swift test
swift_bin_path="$(swift build --show-bin-path)"

echo "Type-checking the platform-independent app and repository boundaries"
swiftc -typecheck -swift-version 6 -I "$swift_bin_path/Modules" \
    DriveLedger/App/AppEnvironment.swift DriveLedger/App/LedgerViewModel.swift \
    DriveLedger/Data/DemoLedgerRepository.swift DriveLedger/Data/EmptyLedgerRepository.swift \
    DriveLedger/Core/DesignSystem/VietnameseLabels.swift

echo "iOS framework type-checking and Simulator tests require scripts/build_ios.sh and scripts/test_ios.sh on macOS."
