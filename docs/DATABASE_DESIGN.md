# Database design

Phase 1 represents ledger data as Swift value types. The live repository returns an empty snapshot. Demo records are generated in memory with stable identifiers within the fixture. `UserDefaults` stores only the demo preference.

## Phase 2 schema proposal

| Record | Initial persistence fields |
| --- | --- |
| Trip | Stable UUID, status and platform codes, pickup and destination text, timestamps, optional distance, gross fare, tip, commission and additional expense in whole VND |
| Transaction | Stable UUID, income or expense code, description, date, amount in whole VND |
| Later records | Vehicles, custom categories, receipt references, reminder settings, and payment settlements as their features arrive |

Create an explicit SwiftData `VersionedSchema` for the first disk store. Add migration stages and fixture stores when the schema changes. Store canonical UUIDs and enum codes in first-class columns. Map and validate rows at the repository boundary. Surface store-open and save errors. Keep an existing store available for recovery if initialization or migration fails.

For initial CRUD and import operations, make lookup and upsert by UUID part of the same repository operation. Give records modification metadata before adding sync. Implement deterministic reconciliation for competing edits and duplicate logical identifiers before enabling cross-device writes.

## Implemented in Phase 2

`LedgerSchemaV1` (version 1.0.0) defines `TripRecord` and `TransactionRecord`. Enums persist as raw string codes, amounts as `Int64` VND, and every attribute has a default. The container uses `cloudKitDatabase: .none` and `LedgerMigrationPlan` with no stages yet. Row-to-domain mapping happens in `makeTrip()` and `makeTransaction()`. Unknown codes or negative amounts throw `LedgerPersistenceError.invalidRecord`. `SwiftDataLedgerRepository.upsert` rejects duplicate input IDs, matches existing rows by UUID, saves once and rolls back on failure. Duplicate IDs already in the store are reported by `LedgerReporting` before aggregation. There is no UI for writing records yet, so the live store starts empty.

Integration coverage includes transaction updates, duplicate transaction batch rejection and a read-only disk configuration that forces an actual save error after mutations. Tests compare the original records both after rollback and after reopening the store. The Debug-only UI fixture uses a UUID-scoped temporary store, and the production store is never seeded by UI tests. There is no prior released schema to migrate yet; version 1 reopening is the current migration baseline.

## Future iCloud configuration

Start Phase 2 with an explicitly local SwiftData configuration. Before Phase 8, validate the schema against SwiftData and CloudKit restrictions, including optional relationships and default values or optionality for persisted attributes. The app will enforce logical identity because CloudKit cannot enforce SwiftData's uniqueness option. Store receipts as files with record references and design their sync path separately. [Apple's SwiftData sync guide](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)

Phase 8 will need a registered bundle ID, an Apple Developer team, the iCloud capability with a configured private CloudKit container, and the applicable background notification capability. Verify local records remain readable while offline or signed out. Show sync status and timestamp only when observable from supported APIs. Validate eventual delivery, conflicts, and duplicate behavior on two signed-in devices before shipping.
