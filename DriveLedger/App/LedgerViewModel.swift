import DriveLedgerDomain
import Foundation
import Observation

struct LedgerPresentation {
  let snapshot: LedgerSnapshot
  let asOf: Date
  private let today: LedgerReport
  private let lastSevenDays: LedgerReport
  private let thisMonth: LedgerReport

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

  init(environment: AppEnvironment) {
    self.environment = environment
  }

  func save(trip: Trip) async throws {
    guard !demoEnabled, let repository = environment.local as? any LedgerWritingRepository else {
      throw LedgerInputError.readOnly
    }
    try await repository.save(trip: trip)
    try await refreshLiveData()
  }

  func deleteTrip(id: UUID) async throws {
    guard !demoEnabled, let repository = environment.local as? any LedgerWritingRepository else {
      throw LedgerInputError.readOnly
    }
    try await repository.deleteTrip(id: id)
    try await refreshLiveData()
  }

  private func refreshLiveData() async throws {
    let snapshot = try await environment.local.load()
    state = .loaded(try LedgerPresentation(snapshot: snapshot, asOf: environment.now()))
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
