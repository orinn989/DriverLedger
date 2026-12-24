#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]] || ! command -v xcodebuild >/dev/null; then
    echo "iOS builds require macOS with Xcode 16 or newer. Use .github/workflows/ios-ci.yml for hosted validation." >&2
    exit 1
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mode="${1:-simulator}"
if (( $# > 0 )); then shift; fi

case "$mode" in
    simulator)
        xcodebuild -project DriveLedger.xcodeproj -scheme DriveLedger \
            -configuration "${IOS_CONFIGURATION:-Debug}" -destination 'generic/platform=iOS Simulator' \
            -derivedDataPath "${DERIVED_DATA_PATH:-DerivedData}" CODE_SIGNING_ALLOWED=NO build "$@"
        ;;
    archive)
        : "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to your Apple Developer Team ID}"
        : "${BUNDLE_IDENTIFIER:?Set BUNDLE_IDENTIFIER to your registered iOS bundle identifier}"
        archive_path="${ARCHIVE_PATH:-build/DriveLedger.xcarchive}"
        mkdir -p "$(dirname "$archive_path")"
        xcodebuild -project DriveLedger.xcodeproj -scheme DriveLedger \
            -configuration Release -destination 'generic/platform=iOS' \
            -derivedDataPath "${DERIVED_DATA_PATH:-DerivedData}" -archivePath "$archive_path" \
            DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_IDENTIFIER" \
            CODE_SIGN_STYLE=Automatic archive "$@"
        ;;
    unsigned-ipa)
        archive_path="${ARCHIVE_PATH:-build/DriveLedger-unsigned.xcarchive}"
        ipa_path="${IPA_PATH:-build/ipa/DriveLedger-unsigned.ipa}"
        mkdir -p "$(dirname "$archive_path")" "$(dirname "$ipa_path")"
        xcodebuild -project DriveLedger.xcodeproj -scheme DriveLedger \
            -configuration Release -destination 'generic/platform=iOS' -sdk iphoneos \
            -derivedDataPath "${DERIVED_DATA_PATH:-DerivedData}" -archivePath "$archive_path" \
            CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
            archive "$@"
        python3 scripts/package_unsigned_ipa.py \
            "$archive_path/Products/Applications/DriveLedger.app" "$ipa_path"
        ;;
    export)
        : "${EXPORT_OPTIONS_PLIST:?Set EXPORT_OPTIONS_PLIST to the distribution options plist from Xcode}"
        xcodebuild -exportArchive -archivePath "${ARCHIVE_PATH:-build/DriveLedger.xcarchive}" \
            -exportOptionsPlist "$EXPORT_OPTIONS_PLIST" -exportPath "${EXPORT_PATH:-build/export}" "$@"
        ;;
    *)
        echo "Usage: scripts/build_ios.sh [simulator|unsigned-ipa|archive|export] [xcodebuild arguments]" >&2
        exit 2
        ;;
esac
