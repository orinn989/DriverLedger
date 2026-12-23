import DriveLedgerDomain
import Foundation

extension AppEnvironment {
  /// Live data comes from the local SwiftData store. Demo data stays isolated in memory.
  static let production: Self = {
    let repository: any LedgerRepository
    do {
      repository = SwiftDataLedgerRepository(modelContainer: try LedgerStore.makeContainer())
    } catch {
      repository = UnavailableLedgerRepository()
    }
    return Self(
      local: repository,
      demo: { DemoLedgerRepository(asOf: $0) },
      now: { Date() }
    )
  }()
}
