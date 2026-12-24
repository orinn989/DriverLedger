# Backup and optional iCloud sync

The user wants a complete local app installed through Sideloadly, without iCloud/CloudKit or a paid Apple Developer account. The default target has no CloudKit entitlement or container identifier and hides the cloud settings link. Local writes, reports and backup require neither iCloud nor network access. The optional adapter below is retained for a future opt-in build and is outside the required personal-install scope.

## JSON backup

Settings → Sao lưu và khôi phục exports every persisted domain table. Format version 1 carries schema version 3, a creation date and a snapshot. Money is an exact nonnegative Int64 number of dong. Dates use Foundation JSON's numeric seconds since 2001-01-01, preserving fractional timestamps. UUIDs remain stable. The decoder rejects unsupported versions, negative amounts, oversized files (50 MiB), duplicate identities, broken references and inconsistent financial/vehicle data. Files are personal data and are not encrypted by this exporter.

Import first validates the entire graph and previews counts. Merge preserves records outside the file and takes the file's version for shared UUIDs; invalid graph merges are refused. Replace is explicitly confirmed. Before mutation, a protected local recovery copy is retained and the repository compares the current graph against the preview's graph. Changed data requires a new preview. All table deletions/inserts share one SwiftData save; a failed save is rolled back. Export the latest pre-restore copy from the same screen when needed. This recovery copy is local and does not replace an external backup.

## Prepared CloudKit integration

The adapter is manually invoked from Settings; it does not silently enable synchronization. It uses the user's private CloudKit database, record type `DriveLedgerLedger`, record ID `ledger-v1`, and a `snapshot` CKAsset containing the same validated archive. This bounded whole-ledger transport suits a personal ledger; it does not implement collaborative sharing or continuous background sync.

The last jointly applied snapshot supplies the three-way merge base, scoped separately to the container and Apple account. Independent UUID changes merge deterministically. Concurrent edit/edit and edit/delete cases require an explicit preference. Cross-record conflicts never create an invalid graph: the user must keep a complete local or remote graph, or cancel. A server change tag protects uploads against concurrent writes. Local compare-and-swap checks both before and after the upload protect edits made during network operations. The merge base advances only after both stores accept the candidate. Failures preserve the local ledger and recovery copy; recheck the cloud after any partial completion.

## Enable later with an Apple Developer team

1. Register the final Bundle ID and a private iCloud container in the Apple Developer account. Enable iCloud/CloudKit for that app ID and configure signing in Xcode.
2. Add the iCloud capability and the registered container to the app target using Xcode. Keep its generated entitlements in a dedicated reviewed configuration; never add signing credentials or provisioning profiles to Git.
3. Set the app Info.plist string `DriveLedgerCloudKitContainerIdentifier` to that registered container identifier in the enabled configuration. Leave it absent in local-only builds. Match the entitlement and container exactly.
4. Initialize the development schema with record type `DriveLedgerLedger` and CKAsset field `snapshot`; test before deploying that schema to Production in CloudKit Console. A schema deployment is a separate release action.
5. Verify on two signed physical devices using one test account: first upload/download, independent offline edits, same-record conflicts, delete versus new payment, stale previews, concurrent upload, account switching, network interruption, quota error and local restore after a failed sync. Confirm no live ledger is lost or duplicated.

CloudKit account/capability/signing and two-device verification are pending. Simulator compilation and domain merge tests cannot establish successful production synchronization.
