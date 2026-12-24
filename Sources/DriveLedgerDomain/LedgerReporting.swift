import Foundation

public struct FinancialSummary: Equatable, Sendable {
  public private(set) var grossRevenue: Int64 = 0
  public private(set) var operatingExpenses: Int64 = 0
  public private(set) var commission: Int64 = 0
  public private(set) var totalCosts: Int64 = 0
  public private(set) var completedTrips = 0
  public private(set) var distanceKilometers = 0.0
  public private(set) var hasRecordedDistance = false
  private var tripRevenue: Int64 = 0

  public var profit: Int64 { grossRevenue - totalCosts }
  public var averageTripRevenue: Int64? {
    completedTrips == 0 ? nil : tripRevenue / Int64(completedTrips)
  }
  public var averageProfitPerTrip: Int64? {
    completedTrips == 0 ? nil : profit / Int64(completedTrips)
  }

  mutating func include(_ trip: Trip) throws {
    let revenue = try checkedSum(trip.fare.amount, trip.tip.amount)
    grossRevenue = try checkedSum(grossRevenue, revenue)
    tripRevenue = try checkedSum(tripRevenue, revenue)
    operatingExpenses = try checkedSum(operatingExpenses, trip.additionalExpense.amount)
    commission = try checkedSum(commission, trip.commission.amount)
    totalCosts = try checkedSum(operatingExpenses, commission)
    completedTrips += 1
    if let distance = trip.distanceKilometers {
      let total = distanceKilometers + distance
      guard distance >= 0, total.isFinite else { throw LedgerError.invalidDistance }
      distanceKilometers = total
      hasRecordedDistance = true
    }
  }

  mutating func include(_ transaction: LedgerTransaction) throws {
    switch transaction.kind {
    case .income:
      grossRevenue = try checkedSum(grossRevenue, transaction.amount.amount)
    case .expense:
      operatingExpenses = try checkedSum(operatingExpenses, transaction.amount.amount)
      totalCosts = try checkedSum(operatingExpenses, commission)
    }
  }

  private func checkedSum(_ lhs: Int64, _ rhs: Int64) throws -> Int64 {
    let (value, overflow) = lhs.addingReportingOverflow(rhs)
    guard !overflow else { throw LedgerError.amountOverflow }
    return value
  }
}

public struct LedgerReport: Equatable, Sendable {
  public struct Day: Identifiable, Equatable, Sendable {
    public let date: Date
    public let summary: FinancialSummary

    public var id: Date { date }
  }

  public let summary: FinancialSummary
  public let days: [Day]

  public var chartGranularity: LedgerChartGranularity {
    days.count <= 31 ? .day : (days.count <= 366 ? .week : .month)
  }

  public func chartBuckets(calendar: Calendar = LedgerCalendar.vietnam) throws
    -> [LedgerChartBucket]
  {
    var buckets: [Date: LedgerChartBucket] = [:]
    let component: Calendar.Component
    switch chartGranularity {
    case .day: component = .day
    case .week: component = .weekOfYear
    case .month: component = .month
    }
    for day in days {
      guard let start = calendar.dateInterval(of: component, for: day.date)?.start else {
        throw LedgerError.invalidPeriod
      }
      let date = max(start, days.first?.date ?? start)
      let previous = buckets[date]
      let (revenue, revenueOverflow) = (previous?.grossRevenue ?? 0).addingReportingOverflow(
        day.summary.grossRevenue)
      let (cost, costOverflow) = (previous?.totalCosts ?? 0).addingReportingOverflow(
        day.summary.totalCosts)
      guard !revenueOverflow, !costOverflow else { throw LedgerError.amountOverflow }
      buckets[date] = LedgerChartBucket(date: date, grossRevenue: revenue, totalCosts: cost)
    }
    return buckets.values.sorted { $0.date < $1.date }
  }
}

public enum LedgerChartGranularity: Equatable, Sendable { case day, week, month }

public struct LedgerChartBucket: Identifiable, Equatable, Sendable {
  public var id: Date { date }
  public let date: Date
  public let grossRevenue: Int64
  public let totalCosts: Int64
}

/// Aggregates completed trips and standalone transactions in a half-open date interval.
public struct LedgerReporting: Sendable {
  private let calendar: Calendar
  private let snapshot: LedgerSnapshot
  private let sortedTrips: [Trip]

  public init(snapshot: LedgerSnapshot, calendar: Calendar = LedgerCalendar.vietnam) throws {
    var tripIDs = Set<UUID>()
    for trip in snapshot.trips where !tripIDs.insert(trip.id).inserted {
      throw LedgerError.duplicateTrip(trip.id)
    }
    var transactionIDs = Set<UUID>()
    for transaction in snapshot.transactions where !transactionIDs.insert(transaction.id).inserted {
      throw LedgerError.duplicateTransaction(transaction.id)
    }
    self.snapshot = snapshot
    sortedTrips = snapshot.trips.sorted { $0.id.uuidString < $1.id.uuidString }
    self.calendar = calendar
  }

  public func report(in interval: DateInterval) throws -> LedgerReport {
    guard interval.duration > 0 else { throw LedgerError.invalidPeriod }
    var summary = FinancialSummary()
    var daily: [Date: FinancialSummary] = [:]

    for trip in sortedTrips
    where trip.status == .completed && includes(trip.accountingDate, in: interval) {
      try summary.include(trip)
      try daily[calendar.startOfDay(for: trip.accountingDate), default: FinancialSummary()].include(
        trip)
    }
    for transaction in snapshot.transactions where includes(transaction.date, in: interval) {
      try summary.include(transaction)
      try daily[calendar.startOfDay(for: transaction.date), default: FinancialSummary()].include(
        transaction)
    }

    var days: [LedgerReport.Day] = []
    var date = calendar.startOfDay(for: interval.start)
    while date < interval.end {
      days.append(.init(date: date, summary: daily[date] ?? FinancialSummary()))
      guard let next = calendar.date(byAdding: .day, value: 1, to: date), next > date else {
        throw LedgerError.invalidPeriod
      }
      date = next
    }

    return LedgerReport(summary: summary, days: days)
  }

  /// Validates checked totals without creating an unbounded sequence of daily buckets.
  public func allTimeSummary() throws -> FinancialSummary {
    var summary = FinancialSummary()
    for trip in sortedTrips where trip.status == .completed {
      try summary.include(trip)
    }
    for transaction in snapshot.transactions {
      try summary.include(transaction)
    }
    return summary
  }

  private func includes(_ date: Date, in interval: DateInterval) -> Bool {
    date >= interval.start && date < interval.end
  }
}
