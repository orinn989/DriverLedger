import DriveLedgerDomain

struct EmptyLedgerRepository: LedgerRepository {
  func load() async throws -> LedgerSnapshot {
    .empty
  }
}
