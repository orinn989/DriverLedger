import DriveLedgerDomain

import Foundation

import LocalAuthentication

import Observation

@preconcurrency import UserNotifications

actor NativeDeadlineReminders: DeadlineReminderScheduling {
  static let shared = NativeDeadlineReminders()
  private let center = UNUserNotificationCenter.current()
  private let defaults = UserDefaults.standard
  private let preferenceKey = "DriveLedgerDeadlineReminderIDs"
  private let scheduledKey = "DriveLedgerDeadlineScheduledDueDates"
  private var scheduledDates: [String: Double] {
    (defaults.dictionary(forKey: scheduledKey) ?? [:]).compactMapValues {
      ($0 as? NSNumber)?.doubleValue
    }
  }

  private var enabledIDs: Set<String> { Set(defaults.stringArray(forKey: preferenceKey) ?? []) }
  private func identifier(_ id: UUID) -> String { "DriveLedger.deadline.\(id.uuidString)" }

  func isEnabled(deadlineID: UUID) -> Bool { enabledIDs.contains(deadlineID.uuidString) }

  func enable(deadline: VehicleDeadline, now: Date) async throws {
    guard let fire = DeadlineReminderPlan.fireDate(for: deadline, now: now) else {
      throw LedgerCapabilityError.deadlineExpired
    }
    guard enabledIDs.contains(deadline.id.uuidString) || enabledIDs.count < 60 else {
      throw LedgerCapabilityError.tooManyReminders
    }
    guard try await center.requestAuthorization(options: [.alert, .sound]) else {
      throw LedgerCapabilityError.notificationsDenied
    }
    try await schedule(deadlineID: deadline.id, at: fire)
    var dates = scheduledDates
    dates[deadline.id.uuidString] = deadline.dueDate.timeIntervalSince1970
    defaults.set(dates, forKey: scheduledKey)
    var ids = enabledIDs
    ids.insert(deadline.id.uuidString)
    defaults.set(Array(ids).sorted(), forKey: preferenceKey)
  }

  func disable(deadlineID: UUID) {
    center.removePendingNotificationRequests(withIdentifiers: [identifier(deadlineID)])
    center.removeDeliveredNotifications(withIdentifiers: [identifier(deadlineID)])
    var ids = enabledIDs
    ids.remove(deadlineID.uuidString)
    defaults.set(Array(ids).sorted(), forKey: preferenceKey)
    var dates = scheduledDates
    dates.removeValue(forKey: deadlineID.uuidString)
    defaults.set(dates, forKey: scheduledKey)
  }

  func synchronize(deadlines: [VehicleDeadline], now: Date) async {
    let existing = Set(deadlines.map { $0.id.uuidString })
    for id in enabledIDs.subtracting(existing) {
      if let uuid = UUID(uuidString: id) { disable(deadlineID: uuid) }
    }
    let settings = await center.notificationSettings()
    guard
      settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    else { return }
    for deadline in deadlines where enabledIDs.contains(deadline.id.uuidString) {
      if scheduledDates[deadline.id.uuidString] == deadline.dueDate.timeIntervalSince1970
        && !deadline.isCompleted
      {
        continue
      }
      if let fire = DeadlineReminderPlan.fireDate(for: deadline, now: now) {
        do {
          try await schedule(deadlineID: deadline.id, at: fire)
          var dates = scheduledDates
          dates[deadline.id.uuidString] = deadline.dueDate.timeIntervalSince1970
          defaults.set(dates, forKey: scheduledKey)
        } catch {  // Retain the opt-in so a later foreground synchronization can retry.
        }
      } else {
        center.removePendingNotificationRequests(withIdentifiers: [identifier(deadline.id)])
        var dates = scheduledDates
        dates.removeValue(forKey: deadline.id.uuidString)
        defaults.set(dates, forKey: scheduledKey)
      }
    }
  }

  private func schedule(deadlineID: UUID, at date: Date) async throws {
    let content = UNMutableNotificationContent()
    content.title = "Nhắc hạn phương tiện"
    content.body = "Bạn có hạn xe cần kiểm tra. Mở DriveLedger để xem chi tiết."
    content.sound = .default
    var components = LedgerCalendar.vietnam.dateComponents(
      [.year, .month, .day, .hour, .minute, .second], from: date)
    components.timeZone = LedgerCalendar.vietnam.timeZone
    let request = UNNotificationRequest(
      identifier: identifier(deadlineID), content: content,
      trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
    try await center.add(request)
  }
}
@MainActor
@Observable
final class AppPrivacyController {
  @ObservationIgnored private var generation = UUID()
  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private let authentication: (@MainActor (String) async -> Bool)?
  private(set) var enabled: Bool
  private(set) var locked: Bool
  private(set) var authenticating = false
  var message: String?

  init(
    defaults: UserDefaults = .standard, authentication: (@MainActor (String) async -> Bool)? = nil
  ) {
    self.defaults = defaults
    self.authentication = authentication
    let enabled = defaults.bool(forKey: "DriveLedgerLockEnabled")
    self.enabled = enabled
    locked = enabled
  }

  func setEnabled(_ value: Bool) async {
    guard value != enabled, !authenticating else { return }
    let attempt = generation
    guard await authenticate(reason: value ? "Bật khóa sổ thu chi" : "Tắt khóa sổ thu chi") else {
      return
    }
    guard generation == attempt else { return }
    enabled = value
    locked = false
    defaults.set(value, forKey: "DriveLedgerLockEnabled")
  }

  func lock() {
    generation = UUID()
    if enabled { locked = true }
  }

  func unlock() async {
    guard locked, !authenticating else { return }
    let attempt = generation
    if await authenticate(reason: "Mở sổ thu chi của bạn"), generation == attempt { locked = false }
  }

  private func authenticate(reason: String) async -> Bool {
    authenticating = true
    defer { authenticating = false }
    if let authentication { return await authentication(reason) }
    let context = LAContext()
    context.localizedCancelTitle = "Hủy"
    var error: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
      message = "Thiết bị cần được đặt mã khóa để dùng tính năng này."
      return false
    }
    do {
      return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
    } catch {
      if let failure = error as? LAError,
        failure.code == .userCancel || failure.code == .systemCancel || failure.code == .appCancel
      {
        return false
      }
      message =
        "Chưa thể xác thực. Bạn có thể thử lại bằng Face ID, Touch ID hoặc mã khóa thiết bị."
      return false
    }
  }
}
