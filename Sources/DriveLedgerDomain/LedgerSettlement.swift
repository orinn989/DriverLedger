import Foundation

public enum CommissionSettlementMode: String, CaseIterable, Sendable, Codable {
  case withheld, separate
}
public enum TripPaymentKind: String, CaseIterable, Sendable, Codable {
  case payout, commission
}
public struct TripSettlement: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let mode: CommissionSettlementMode

  public init(tripID: UUID, mode: CommissionSettlementMode) {
    id = tripID
    self.mode = mode
  }
}
public struct TripPayment: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let tripID: UUID
  public let kind: TripPaymentKind
  public let amount: VND
  public let date: Date

  public init(id: UUID = UUID(), tripID: UUID, kind: TripPaymentKind, amount: VND, date: Date) {
    self.id = id
    self.tripID = tripID
    self.kind = kind
    self.amount = amount
    self.date = date
  }
}
public struct LedgerCategory: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let name: String
  public let kind: TransactionKind

  public init(id: UUID = UUID(), name: String, kind: TransactionKind) {
    self.id = id
    self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    self.kind = kind
  }
}
public struct TransactionCategoryAssignment: Identifiable, Equatable, Sendable, Codable {
  public var id: UUID { transactionID }
  public let transactionID: UUID
  public let categoryID: UUID

  public init(transactionID: UUID, categoryID: UUID) {
    self.transactionID = transactionID
    self.categoryID = categoryID
  }
}
public enum LedgerSettlementError: Error, Equatable, Sendable {
  case duplicateIdentity(UUID)
  case missingTrip(UUID)
  case incompleteTrip(UUID)
  case invalidCategory(UUID)
  case invalidPayment(UUID)
  case overpayment(UUID)
  case incompatibleCommissionMode(UUID)
}
public struct TripBalance: Equatable, Sendable {
  public let expectedPayout: Int64
  public let received: Int64
  public let commissionPayable: Int64
  public let commissionPaid: Int64
  public var receivable: Int64 { expectedPayout - received }
  public var unpaidCommission: Int64 { commissionPayable - commissionPaid }
}
public struct CashSummary: Equatable, Sendable {
  public internal(set) var received: Int64 = 0
  public internal(set) var spent: Int64 = 0
  public internal(set) var receivable: Int64 = 0
  public internal(set) var unpaidCommission: Int64 = 0
  public var net: Int64 { received - spent }
}
public struct LedgerSettlementReporting: Sendable {
  private let snapshot: LedgerSnapshot
  private let tripsByID: [UUID: Trip]
  private let modesByID: [UUID: CommissionSettlementMode]
  private let paymentsByTrip: [UUID: [TripPayment]]

  public init(snapshot: LedgerSnapshot) throws {
    _ = try LedgerReporting(snapshot: snapshot).allTimeSummary()
    try Self.validateIdentitiesAndLinks(snapshot)
    self.snapshot = snapshot
    tripsByID = Dictionary(uniqueKeysWithValues: snapshot.trips.map { ($0.id, $0) })
    modesByID = Dictionary(uniqueKeysWithValues: snapshot.settlements.map { ($0.id, $0.mode) })
    paymentsByTrip = Dictionary(grouping: snapshot.payments, by: \.tripID)
    for trip in snapshot.trips { _ = try balance(for: trip.id) }
  }

  public func mode(for tripID: UUID) -> CommissionSettlementMode {
    modesByID[tripID] ?? .separate
  }

  public func balance(for tripID: UUID, before end: Date? = nil) throws -> TripBalance {
    guard let trip = tripsByID[tripID] else {
      throw LedgerSettlementError.missingTrip(tripID)
    }
    let events = (paymentsByTrip[tripID] ?? []).filter { event in
      end.map { event.date < $0 } ?? true
    }
    if trip.status != .completed {
      guard events.isEmpty else { throw LedgerSettlementError.incompleteTrip(tripID) }
      return TripBalance(expectedPayout: 0, received: 0, commissionPayable: 0, commissionPaid: 0)
    }
    let gross = try checkedAdd(trip.fare.amount, trip.tip.amount)
    let withheld = mode(for: tripID) == .withheld
    if withheld && trip.commission.amount > gross {
      throw LedgerSettlementError.incompatibleCommissionMode(tripID)
    }
    var received: Int64 = 0
    var paid: Int64 = 0
    for event in events {
      guard event.date.timeIntervalSince1970.isFinite,
        event.date >= trip.accountingDate
      else { throw LedgerSettlementError.invalidPayment(event.id) }
      switch event.kind {
      case .payout: received = try checkedAdd(received, event.amount.amount)
      case .commission:
        guard !withheld else { throw LedgerSettlementError.incompatibleCommissionMode(tripID) }
        paid = try checkedAdd(paid, event.amount.amount)
      }
    }
    let expected = withheld ? gross - trip.commission.amount : gross
    let payable = withheld ? 0 : trip.commission.amount
    guard received <= expected, paid <= payable else {
      throw LedgerSettlementError.overpayment(tripID)
    }
    return TripBalance(
      expectedPayout: expected, received: received, commissionPayable: payable, commissionPaid: paid
    )
  }

  public func report(in interval: DateInterval) throws -> CashSummary {
    guard interval.duration > 0 else { throw LedgerError.invalidPeriod }
    var result = CashSummary()
    for transaction in snapshot.transactions where includes(transaction.date, in: interval) {
      if transaction.kind == .income {
        result.received = try checkedAdd(result.received, transaction.amount.amount)
      } else {
        result.spent = try checkedAdd(result.spent, transaction.amount.amount)
      }
    }
    for event in snapshot.payments where includes(event.date, in: interval) {
      if event.kind == .payout {
        result.received = try checkedAdd(result.received, event.amount.amount)
      } else {
        result.spent = try checkedAdd(result.spent, event.amount.amount)
      }
    }
    for trip in snapshot.trips where trip.status == .completed {
      if includes(trip.accountingDate, in: interval) {
        result.spent = try checkedAdd(result.spent, trip.additionalExpense.amount)
      }
      if trip.accountingDate < interval.end {
        let balance = try balance(for: trip.id, before: interval.end)
        result.receivable = try checkedAdd(result.receivable, balance.receivable)
        result.unpaidCommission = try checkedAdd(result.unpaidCommission, balance.unpaidCommission)
      }
    }
    return result
  }

  private func includes(_ date: Date, in interval: DateInterval) -> Bool {
    date >= interval.start && date < interval.end
  }

  private func checkedAdd(_ lhs: Int64, _ rhs: Int64) throws -> Int64 {
    let (value, overflow) = lhs.addingReportingOverflow(rhs)
    guard !overflow else { throw LedgerError.amountOverflow }
    return value
  }

  private static func validateIdentitiesAndLinks(_ snapshot: LedgerSnapshot) throws {
    for ids in [
      snapshot.categories.map(\.id), snapshot.assignments.map(\.id),
      snapshot.settlements.map(\.id), snapshot.payments.map(\.id),
    ] {
      var seen = Set<UUID>()
      for id in ids where !seen.insert(id).inserted {
        throw LedgerSettlementError.duplicateIdentity(id)
      }
    }
    let trips = Set(snapshot.trips.map(\.id))
    for id in snapshot.settlements.map(\.id) + snapshot.payments.map(\.tripID)
    where !trips.contains(id) {
      throw LedgerSettlementError.missingTrip(id)
    }
    for category in snapshot.categories where category.name.isEmpty {
      throw LedgerSettlementError.invalidCategory(category.id)
    }
    let transactions = Dictionary(uniqueKeysWithValues: snapshot.transactions.map { ($0.id, $0) })
    let categories = Dictionary(uniqueKeysWithValues: snapshot.categories.map { ($0.id, $0) })
    for assignment in snapshot.assignments {
      guard
        let transaction = transactions[assignment.transactionID],
        let category = categories[assignment.categoryID],
        category.kind == transaction.kind
      else { throw LedgerSettlementError.invalidCategory(assignment.categoryID) }
    }
  }
}
