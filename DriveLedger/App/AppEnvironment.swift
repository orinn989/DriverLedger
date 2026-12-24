import DriveLedgerDomain
import Foundation

struct AppEnvironment: Sendable {
  let local: any LedgerRepository
  let demo: @Sendable (Date) -> any LedgerRepository
  let now: @Sendable () -> Date
  var reminders: (any DeadlineReminderScheduling)? = nil
  var cloud: (any LedgerCloudSynchronizing)? = nil

  func repository(demoEnabled: Bool, asOf: Date) -> any LedgerRepository {
    if demoEnabled { return demo(asOf) }
    return local
  }
}
