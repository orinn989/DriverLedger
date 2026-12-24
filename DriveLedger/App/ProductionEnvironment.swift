import DriveLedgerDomain
import Foundation

extension AppEnvironment {
  /// Live data comes from the local SwiftData store. Demo data stays isolated in memory.
  static let production: Self = {
    #if DEBUG
      if let value = ProcessInfo.processInfo.environment["DRIVELEDGER_UI_TEST_STORE_ID"],
        let id = UUID(uuidString: value)
      {
        return .uiTest(storeID: id)
      }
    #endif
    let repository: any LedgerRepository
    do {
      repository = SwiftDataLedgerRepository(modelContainer: try LedgerStore.makeContainer())
    } catch {
      repository = UnavailableLedgerRepository()
    }
    return Self(
      local: repository,
      demo: { DemoLedgerRepository(asOf: $0) },
      now: { Date() }, reminders: NativeDeadlineReminders.shared
    )
  }()
}
