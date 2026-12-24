import DriveLedgerDomain
import Foundation
import Observation

actor LedgerPresentationBuilder {
  static let shared = LedgerPresentationBuilder()
  func build(snapshot: LedgerSnapshot, asOf: Date) throws -> LedgerPresentation {
    try LedgerPresentation(snapshot: snapshot, asOf: asOf)
  }
}

struct LedgerPresentation: Sendable {
  let snapshot: LedgerSnapshot
  let asOf: Date
  private let reports: [ReportPeriod: LedgerReport]
  private let cashReports: [ReportPeriod: CashSummary]
  private let previousReports: [ReportPeriod: LedgerReport]
  let trips: [Trip]
  let transactions: [LedgerTransaction]

  init(snapshot: LedgerSnapshot, asOf: Date) throws {
    _ = try LedgerVehicleValidation(snapshot: snapshot)
    self.snapshot = snapshot
    self.asOf = asOf
    let calendar = LedgerCalendar.vietnam
    let reporting = try LedgerReporting(snapshot: snapshot, calendar: calendar)
    let cash = try LedgerSettlementReporting(snapshot: snapshot)
    var reports: [ReportPeriod: LedgerReport] = [:]
    var cashReports: [ReportPeriod: CashSummary] = [:]
    var previousReports: [ReportPeriod: LedgerReport] = [:]
    for period in ReportPeriod.allCases {
      let interval = try period.interval(containing: asOf, calendar: calendar)
      reports[period] = try reporting.report(in: interval)
      cashReports[period] = try cash.report(in: interval)
      previousReports[period] = try reporting.report(
        in: period.previousInterval(containing: asOf, calendar: calendar))
    }
    self.reports = reports
    self.cashReports = cashReports
    self.previousReports = previousReports
    trips = snapshot.trips.sorted {
      $0.startedAt == $1.startedAt
        ? $0.id.uuidString < $1.id.uuidString : $0.startedAt > $1.startedAt
    }
    transactions = snapshot.transactions.sorted {
      $0.date == $1.date ? $0.id.uuidString < $1.id.uuidString : $0.date > $1.date
    }
  }

  func cash(for period: ReportPeriod) -> CashSummary {
    guard let cash = cashReports[period] else {
      preconditionFailure("Every report period must be prepared")
    }
    return cash
  }

  func report(for period: ReportPeriod) -> LedgerReport {
    guard let report = reports[period] else {
      preconditionFailure("Every report period must be prepared")
    }
    return report
  }

  func report(in interval: DateInterval) throws -> LedgerReport {
    try LedgerReporting(snapshot: snapshot).report(in: interval)
  }

  func cash(in interval: DateInterval) throws -> CashSummary {
    try LedgerSettlementReporting(snapshot: snapshot).report(in: interval)
  }

  func previousReport(for period: ReportPeriod) throws -> LedgerReport {
    guard let report = previousReports[period] else { throw LedgerError.invalidPeriod }
    return report
  }
}
enum LedgerLoadState {
  case loading
  case loaded(LedgerPresentation)
  case failed
}
@MainActor
@Observable
final class LedgerViewModel {
  private let environment: AppEnvironment
  private(set) var state: LedgerLoadState = .loading
  private(set) var demoEnabled = false

  var presentation: LedgerPresentation? {
    if case .loaded(let presentation) = state { return presentation }
    return nil
  }

  init(environment: AppEnvironment) {
    self.environment = environment
  }

  func save(trip: Trip) async throws {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerWritingRepository else {
      throw LedgerInputError.storeUnavailable
    }
    try await repository.save(trip: trip)
    try await refreshLiveData()
  }

  func deleteTrip(id: UUID) async throws {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerWritingRepository else {
      throw LedgerInputError.storeUnavailable
    }
    try await repository.deleteTrip(id: id)
    try await refreshLiveData()
  }

  private func refreshLiveData() async throws {
    let snapshot = try await environment.local.load()
    let presentation = try await LedgerPresentationBuilder.shared.build(
      snapshot: snapshot, asOf: environment.now())
    guard !demoEnabled else { return }
    state = .loaded(presentation)
    await environment.reminders?.synchronize(deadlines: snapshot.deadlines, now: environment.now())
  }

  func reminderEnabled(deadlineID: UUID) async -> Bool {
    await environment.reminders?.isEnabled(deadlineID: deadlineID) ?? false
  }

  func liveSnapshotForArchive() async throws -> LedgerSnapshot {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    return try await environment.local.load()
  }

  var cloudConfigured: Bool { environment.cloud != nil }

  func prepareCloudSync() async throws -> LedgerSyncPreview {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let cloud = environment.cloud else { throw LedgerArchiveError.cloudNotConfigured }
    return try await cloud.prepare()
  }

  func applyCloudSync(previewID: UUID, resolution: LedgerSyncResolution) async throws -> Date {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let cloud = environment.cloud else { throw LedgerArchiveError.cloudNotConfigured }
    let date = try await cloud.apply(previewID: previewID, resolution: resolution)
    try await refreshLiveData()
    return date
  }

  func lastCloudSync() async -> Date? { await environment.cloud?.lastSuccessfulSync() }

  func restore(_ snapshot: LedgerSnapshot, expected: LedgerSnapshot) async throws {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerArchiveRepository else {
      throw LedgerInputError.storeUnavailable
    }
    try await repository.replaceSnapshot(snapshot, expected: expected)
    try await refreshLiveData()
  }

  func setReminder(deadline: VehicleDeadline, enabled: Bool) async throws {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let reminders = environment.reminders else { throw LedgerCapabilityError.unavailable }
    if enabled {
      try await reminders.enable(deadline: deadline, now: environment.now())
    } else {
      await reminders.disable(deadlineID: deadline.id)
    }
  }

  private func financeRepository() throws -> any LedgerFinanceRepository {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerFinanceRepository else {
      throw LedgerInputError.storeUnavailable
    }
    return repository
  }

  private func vehicleRepository() throws -> any LedgerVehicleRepository {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerVehicleRepository else {
      throw LedgerInputError.storeUnavailable
    }
    return repository
  }

  func save(vehicle: LedgerVehicle) async throws {
    try await vehicleRepository().save(vehicle: vehicle)
    try await refreshLiveData()
  }

  func assignTrip(id: UUID, vehicleID: UUID?) async throws {
    try await vehicleRepository().assignTrip(id: id, vehicleID: vehicleID)
    try await refreshLiveData()
  }

  func saveVehicleExpense(
    transaction: LedgerTransaction, vehicleID: UUID, categoryID: UUID?,
    maintenanceOdometer: Int64?, notes: String
  ) async throws {
    try await vehicleRepository().saveVehicleExpense(
      transaction: transaction, vehicleID: vehicleID,
      categoryID: categoryID, maintenanceOdometer: maintenanceOdometer, notes: notes)
    try await refreshLiveData()
  }

  func save(deadline: VehicleDeadline) async throws {
    try await vehicleRepository().save(deadline: deadline)
    try await refreshLiveData()
  }

  func deleteDeadline(id: UUID) async throws {
    try await vehicleRepository().deleteDeadline(id: id)
    try await refreshLiveData()
  }

  func save(transaction: LedgerTransaction, categoryID: UUID?) async throws {
    try await financeRepository().save(transaction: transaction, categoryID: categoryID)
    try await refreshLiveData()
  }

  func deleteTransaction(id: UUID) async throws {
    try await financeRepository().deleteTransaction(id: id)
    try await refreshLiveData()
  }

  func save(category: LedgerCategory) async throws {
    try await financeRepository().save(category: category)
    try await refreshLiveData()
  }

  func deleteCategory(id: UUID) async throws {
    try await financeRepository().deleteCategory(id: id)
    try await refreshLiveData()
  }

  func save(settlement: TripSettlement) async throws {
    try await financeRepository().save(settlement: settlement)
    try await refreshLiveData()
  }

  func save(payment: TripPayment) async throws {
    try await financeRepository().save(payment: payment)
    try await refreshLiveData()
  }

  func deletePayment(id: UUID) async throws {
    try await financeRepository().deletePayment(id: id)
    try await refreshLiveData()
  }

  func load(demoEnabled: Bool) async {
    guard !Task.isCancelled else { return }
    self.demoEnabled = demoEnabled
    state = .loading
    do {
      let asOf = environment.now()
      let snapshot = try await environment.repository(demoEnabled: demoEnabled, asOf: asOf).load()
      try Task.checkCancellation()
      let presentation = try await LedgerPresentationBuilder.shared.build(
        snapshot: snapshot, asOf: asOf)
      try Task.checkCancellation()
      guard self.demoEnabled == demoEnabled else { return }
      state = .loaded(presentation)
      if !demoEnabled {
        await environment.reminders?.synchronize(deadlines: snapshot.deadlines, now: asOf)
      }
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      state = .failed
    }
  }
}
