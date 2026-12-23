import DriveLedgerDomain
import Foundation

struct AppEnvironment: Sendable {
  let local: any LedgerRepository
  let demo: @Sendable (Date) -> any LedgerRepository
  let now: @Sendable () -> Date

  static let production = Self(
    local: EmptyLedgerRepository(),
    demo: { DemoLedgerRepository(asOf: $0) },
    now: { Date() }
  )

  func repository(demoEnabled: Bool, asOf: Date) -> any LedgerRepository {
    if demoEnabled { return demo(asOf) }
    return local
  }
}
