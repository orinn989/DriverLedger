import DriveLedgerDomain
import Foundation
import Observation

struct LedgerPresentation {
  let snapshot: LedgerSnapshot
  let asOf: Date
  private let today: LedgerReport
  private let lastSevenDays: LedgerReport
  private let thisMonth: LedgerReport
  private let cashToday: CashSummary
  private let cashWeek: CashSummary
  private let cashMonth: CashSummary

  init(snapshot: LedgerSnapshot, asOf: Date) throws {
    self.snapshot = snapshot
    self.asOf = asOf
    let calendar = LedgerCalendar.vietnam
    let reporting = try LedgerReporting(snapshot: snapshot, calendar: calendar)
    today = try reporting.report(
      in: ReportPeriod.today.interval(containing: asOf, calendar: calendar))
    lastSevenDays = try reporting.report(
      in: ReportPeriod.lastSevenDays.interval(containing: asOf, calendar: calendar))
    thisMonth = try reporting.report(
      in: ReportPeriod.thisMonth.interval(containing: asOf, calendar: calendar))
    let cash = try LedgerSettlementReporting(snapshot: snapshot)
    cashToday = try cash.report(
      in: ReportPeriod.today.interval(containing: asOf, calendar: calendar))
    cashWeek = try cash.report(
      in: ReportPeriod.lastSevenDays.interval(containing: asOf, calendar: calendar))
    cashMonth = try cash.report(
      in: ReportPeriod.thisMonth.interval(containing: asOf, calendar: calendar))
  }

  func cash(for period: ReportPeriod) -> CashSummary {
    switch period {
    case .today: cashToday
    case .lastSevenDays: cashWeek
    case .thisMonth: cashMonth
    }
  }

  func report(for period: ReportPeriod) -> LedgerReport {
    switch period {
    case .today: today
    case .lastSevenDays: lastSevenDays
    case .thisMonth: thisMonth
    }
  }

  var trips: [Trip] { snapshot.trips.sorted { $0.startedAt > $1.startedAt } }
  var transactions: [LedgerTransaction] { snapshot.transactions.sorted { $0.date > $1.date } }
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
    state = .loaded(try LedgerPresentation(snapshot: snapshot, asOf: environment.now()))
  }

  private func financeRepository() throws -> any LedgerFinanceRepository {
    guard !demoEnabled else { throw LedgerInputError.readOnly }
    guard let repository = environment.local as? any LedgerFinanceRepository else {
      throw LedgerInputError.storeUnavailable
    }
    return repository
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
      state = .loaded(try LedgerPresentation(snapshot: snapshot, asOf: asOf))
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      state = .failed
    }
  }
}
