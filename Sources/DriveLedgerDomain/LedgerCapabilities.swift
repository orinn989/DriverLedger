import Foundation

public protocol DeadlineReminderScheduling: Sendable {
  func enable(deadline: VehicleDeadline, now: Date) async throws
  func disable(deadlineID: UUID) async
  func synchronize(deadlines: [VehicleDeadline], now: Date) async
  func isEnabled(deadlineID: UUID) async -> Bool
}

public enum LedgerCapabilityError: Error, Sendable {
  case notificationsDenied, deadlineExpired, tooManyReminders, unavailable
}
