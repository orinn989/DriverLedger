import Foundation

public struct PlatformSummary: Identifiable, Equatable, Sendable {
  public let id: TripPlatform
  public let summary: FinancialSummary
}

public struct CategoryTotal: Identifiable, Equatable, Sendable {
  public let categoryID: UUID?
  public let kind: TransactionKind
  public let amount: Int64
  public var id: String { "\(kind.rawValue)/\(categoryID?.uuidString ?? "uncategorized")" }
}

public struct LedgerAnalytics: Sendable {
  private let snapshot: LedgerSnapshot
  private let assignments: [UUID: UUID]

  public init(snapshot: LedgerSnapshot) throws {
    _ = try LedgerSettlementReporting(snapshot: snapshot)
    self.snapshot = snapshot
    assignments = Dictionary(
      uniqueKeysWithValues: snapshot.assignments.map { ($0.transactionID, $0.categoryID) })
  }

  public func platforms(in interval: DateInterval) throws -> [PlatformSummary] {
    guard interval.duration > 0 else { throw LedgerError.invalidPeriod }
    var summaries: [TripPlatform: FinancialSummary] = [:]
    for trip in snapshot.trips.sorted(by: { $0.id.uuidString < $1.id.uuidString })
    where trip.status == .completed && includes(trip.accountingDate, in: interval) {
      try summaries[trip.platform, default: FinancialSummary()].include(trip)
    }
    return summaries.map { PlatformSummary(id: $0.key, summary: $0.value) }.sorted {
      if $0.summary.grossRevenue != $1.summary.grossRevenue {
        return $0.summary.grossRevenue > $1.summary.grossRevenue
      }
      return $0.id.rawValue < $1.id.rawValue
    }
  }

  public func categories(in interval: DateInterval) throws -> [CategoryTotal] {
    guard interval.duration > 0 else { throw LedgerError.invalidPeriod }
    var totals: [CategoryKey: Int64] = [:]
    for transaction in snapshot.transactions where includes(transaction.date, in: interval) {
      let key = CategoryKey(id: assignments[transaction.id], kind: transaction.kind)
      let (total, overflow) = totals[key, default: 0].addingReportingOverflow(
        transaction.amount.amount)
      guard !overflow else { throw LedgerError.amountOverflow }
      totals[key] = total
    }
    return totals.map { CategoryTotal(categoryID: $0.key.id, kind: $0.key.kind, amount: $0.value) }
      .sorted {
        if $0.amount != $1.amount { return $0.amount > $1.amount }
        return $0.id < $1.id
      }
  }

  public static func profitChange(current: Int64, previous: Int64) -> Int64? {
    let (difference, overflow) = current.subtractingReportingOverflow(previous)
    return overflow ? nil : difference
  }

  private func includes(_ date: Date, in interval: DateInterval) -> Bool {
    date >= interval.start && date < interval.end
  }

  private struct CategoryKey: Hashable {
    let id: UUID?
    let kind: TransactionKind
  }
}
