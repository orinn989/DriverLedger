import DriveLedgerDomain
import XCTest

@testable import DriveLedger

private struct CapabilitySnapshotRepository: LedgerRepository {
  let snapshot: LedgerSnapshot
  func load() async throws -> LedgerSnapshot { snapshot }
}

private actor ReminderRecorder: DeadlineReminderScheduling {
  private var ids = Set<UUID>()
  private(set) var enableCount = 0
  private(set) var synchronizationCount = 0
  func enable(deadline: VehicleDeadline, now: Date) {
    ids.insert(deadline.id)
    enableCount += 1
  }
  func disable(deadlineID: UUID) { ids.remove(deadlineID) }
  func isEnabled(deadlineID: UUID) -> Bool { ids.contains(deadlineID) }
  func synchronize(deadlines: [VehicleDeadline], now: Date) { synchronizationCount += 1 }
}

final class CapabilityBoundaryTests: XCTestCase {
  @MainActor
  func testAppLockRequiresAuthenticationToEnableUnlockAndDisable() async throws {
    let suite = "DriveLedgerPrivacyTests-\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let authentication = AuthenticationResult()
    let privacy = AppPrivacyController(defaults: defaults) { _ in authentication.allowed }
    await privacy.setEnabled(true)
    XCTAssertFalse(privacy.enabled)
    authentication.allowed = true
    await privacy.setEnabled(true)
    XCTAssertTrue(privacy.enabled)
    privacy.lock()
    XCTAssertTrue(privacy.locked)
    authentication.allowed = false
    await privacy.unlock()
    XCTAssertTrue(privacy.locked)
    await privacy.setEnabled(false)
    XCTAssertTrue(privacy.enabled)
    authentication.allowed = true
    await privacy.unlock()
    XCTAssertFalse(privacy.locked)
    await privacy.setEnabled(false)
    XCTAssertFalse(privacy.enabled)
  }

  @MainActor
  func testLoadSynchronizesWithoutRequestingOptInAndExplicitActionEnablesReminder() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let vehicle = LedgerVehicle(name: "Xe kiểm thử")
    let deadline = VehicleDeadline(
      vehicleID: vehicle.id, title: "Bảo hiểm", kind: .insurance,
      dueDate: now.addingTimeInterval(10 * 86_400))
    let repository = CapabilitySnapshotRepository(
      snapshot: .init(trips: [], transactions: [], vehicles: [vehicle], deadlines: [deadline]))
    let recorder = ReminderRecorder()
    let model = LedgerViewModel(
      environment: .init(
        local: repository, demo: { _ in repository },
        now: { now }, reminders: recorder))
    await model.load(demoEnabled: false)
    let initialEnabled = await recorder.enableCount
    let syncs = await recorder.synchronizationCount
    XCTAssertEqual(initialEnabled, 0)
    XCTAssertEqual(syncs, 1)
    try await model.setReminder(deadline: deadline, enabled: true)
    let enabled = await model.reminderEnabled(deadlineID: deadline.id)
    XCTAssertTrue(enabled)
    try await model.setReminder(deadline: deadline, enabled: false)
    let disabled = await model.reminderEnabled(deadlineID: deadline.id)
    XCTAssertFalse(disabled)
  }

  @MainActor
  func testDemoNeverEnablesNotifications() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let repository = CapabilitySnapshotRepository(snapshot: .empty)
    let recorder = ReminderRecorder()
    let model = LedgerViewModel(
      environment: .init(
        local: repository, demo: { _ in repository }, now: { now }, reminders: recorder))
    await model.load(demoEnabled: true)
    do {
      try await model.setReminder(
        deadline: .init(vehicleID: UUID(), title: "Hạn mẫu", kind: .other, dueDate: now),
        enabled: true)
      XCTFail("Demo must not enable device notifications")
    } catch { XCTAssertEqual(error as? LedgerInputError, .readOnly) }
    let enabled = await recorder.enableCount
    let synchronized = await recorder.synchronizationCount
    XCTAssertEqual(enabled, 0)
    XCTAssertEqual(synchronized, 0)
  }
}

@MainActor
private final class AuthenticationResult { var allowed = false }
