import DriveLedgerDomain
import Foundation
import SwiftData

enum LedgerStore {
  /// Creates the local-only store. `inMemory` is for previews and tests.
  static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
    let schema = Schema(versionedSchema: LedgerSchemaV3.self)
    let configuration: ModelConfiguration
    if let url {
      configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
    } else {
      configuration = ModelConfiguration(
        schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
    }
    return try ModelContainer(
      for: schema, migrationPlan: LedgerMigrationPlan.self, configurations: [configuration])
  }
}

/// Used when the store cannot be opened. Reads fail so the UI offers a retry and the existing
/// store file is never replaced or deleted.
struct UnavailableLedgerRepository: LedgerRepository {
  func load() async throws -> LedgerSnapshot {
    throw LedgerStoreError.unavailable
  }
}

enum LedgerStoreError: Error {
  case unavailable
}
