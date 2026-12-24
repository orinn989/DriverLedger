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

`LedgerSchemaV1` (version 1.0.0) freezes `TripRecord` and `TransactionRecord`. Enums persist as raw string codes, amounts as `Int64` VND, and every attribute has a default. The container remains local-only (`cloudKitDatabase: .none`). Row-to-domain mapping happens in `makeTrip()` and `makeTransaction()`. Unknown codes or negative amounts throw `LedgerPersistenceError.invalidRecord`. UUID upserts save once; fresh non-autosaving operation contexts prevent failed-save cache mutations from leaking into subsequent reads. Duplicate IDs already in the store are reported before aggregation. The live store starts empty and the labeled demo stays isolated.

Integration coverage includes transaction updates, duplicate transaction batch rejection and a read-only disk configuration that forces an actual save error after mutations. Tests compare the original records both after rollback and after reopening the store. The Debug-only UI fixture uses a UUID-scoped temporary store, and the production store is never seeded by UI tests.

## Phase 4 schema v2

`LedgerSchemaV2` reuses the unchanged v1 trip and transaction entities and adds four tables: categories, transaction/category assignments, trip settlement terms and dated trip payment events. Each has a stable logical UUID and explicit defaults. The migration plan has a lightweight v1→v2 stage; a test creates a real v1 disk store, migrates it and checks that every ledger record survives and new tables remain usable. See [Apple's schema migration guidance](https://developer.apple.com/videos/play/wwdc2023/10195/).

Assignments use the transaction UUID as identity and link only to a category of the same income/expense kind. Removing a category clears its assignments while preserving transactions. Removing a transaction clears its assignment. Removing a trip atomically removes its settlement terms and payments. Payment writes and trip/term edits validate the complete proposed ledger before mutation, including overpayment, missing references, incomplete trips and checked totals. Cash reporting indexes payments by trip so balance validation scales with records and events.

## Phase 6 schema v3

`LedgerSchemaV3` retains the frozen v1/v2 models and adds vehicles, trip/vehicle links, transaction/vehicle links, maintenance metadata and vehicle deadlines. A lightweight v2→v3 stage follows v1→v2. Migration tests open actual v1 and v2 disk stores and verify ledger/category/payment preservation.

Maintenance metadata uses the expense transaction's UUID; the amount and date remain in that single genuine transaction. Creating a maintenance entry, assigning its transaction and updating the vehicle odometer happen in one save. Deleting the expense clears its maintenance and vehicle link; deleting a trip clears its vehicle link. Vehicle archival keeps all history. Validation rejects missing references, duplicate active plates and odometers inconsistent with dated service history. Deadlines use Vietnam calendar dates and can be marked handled or renewed.

## Future iCloud configuration

Start Phase 2 with an explicitly local SwiftData configuration. Before Phase 8, validate the schema against SwiftData and CloudKit restrictions, including optional relationships and default values or optionality for persisted attributes. The app will enforce logical identity because CloudKit cannot enforce SwiftData's uniqueness option. Store receipts as files with record references and design their sync path separately. [Apple's SwiftData sync guide](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)

Phase 8 will need a registered bundle ID, an Apple Developer team, the iCloud capability with a configured private CloudKit container, and the applicable background notification capability. Verify local records remain readable while offline or signed out. Show sync status and timestamp only when observable from supported APIs. Validate eventual delivery, conflicts, and duplicate behavior on two signed-in devices before shipping.
