import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerSettlementTests: XCTestCase {
  private let date = Date(timeIntervalSince1970: 1_800_000_000)

  func testIncompleteTripsHaveNoCashOrOutstandingBalance() throws {
    let trip = Trip(
      id: UUID(), start: "A", destination: "B", startedAt: date, endedAt: nil,
      platform: .grab, status: .cancelled, fare: try VND(Int64.max), commission: .zero,
      additionalExpense: .zero, tip: try VND(Int64.max), distanceKilometers: nil)
    let reporting = try LedgerSettlementReporting(snapshot: .init(trips: [trip], transactions: []))
    let result = try reporting.report(in: .init(start: date, duration: 86_400))
    XCTAssertEqual(result.received, 0)
    XCTAssertEqual(result.receivable, 0)
    XCTAssertEqual(result.unpaidCommission, 0)
  }

  private func trip(status: TripStatus = .completed) throws -> Trip {
    Trip(
      id: UUID(), start: "A", destination: "B", startedAt: date, endedAt: date,
      platform: .grab, status: status, fare: try VND(150_000), commission: try VND(30_000),
      additionalExpense: .zero, tip: .zero, distanceKilometers: nil)
  }

  func testWithheldCommissionReconcilesProfitNetReceiptAndOutstandingOnce() throws {
    let trip = try trip()
    let snapshot = LedgerSnapshot(
      trips: [trip], transactions: [], settlements: [.init(tripID: trip.id, mode: .withheld)],
      payments: [.init(tripID: trip.id, kind: .payout, amount: try VND(120_000), date: date)])
    let cash = try LedgerSettlementReporting(snapshot: snapshot)
    let report = try cash.report(in: .init(start: date, duration: 86_400))
    XCTAssertEqual(report.received, 120_000)
    XCTAssertEqual(report.spent, 0)
    XCTAssertEqual(report.net, 120_000)
    XCTAssertEqual(report.receivable, 0)
    XCTAssertEqual(report.unpaidCommission, 0)
    let profit = try LedgerReporting(snapshot: snapshot).allTimeSummary()
    XCTAssertEqual(profit.grossRevenue, 150_000)
    XCTAssertEqual(profit.commission, 30_000)
    XCTAssertEqual(profit.profit, 120_000)
  }

  func testSeparateCommissionAndPartialPaymentsUseActualDatesAndHalfOpenIntervals() throws {
    let trip = try trip()
    let snapshot = LedgerSnapshot(
      trips: [trip], transactions: [],
      payments: [
        .init(tripID: trip.id, kind: .payout, amount: try VND(100_000), date: date),
        .init(
          tripID: trip.id, kind: .payout, amount: try VND(50_000),
          date: date.addingTimeInterval(86_400)),
        .init(
          tripID: trip.id, kind: .commission, amount: try VND(30_000),
          date: date.addingTimeInterval(86_400)),
      ])
    let reporting = try LedgerSettlementReporting(snapshot: snapshot)
    let today = try reporting.report(in: .init(start: date, duration: 86_400))
    XCTAssertEqual(today.received, 100_000)
    XCTAssertEqual(today.receivable, 50_000)
    XCTAssertEqual(today.unpaidCommission, 30_000)
    let tomorrow = try reporting.report(
      in: .init(start: date.addingTimeInterval(86_400), duration: 86_400))
    XCTAssertEqual(tomorrow.received, 50_000)
    XCTAssertEqual(tomorrow.spent, 30_000)
    XCTAssertEqual(tomorrow.receivable, 0)
    XCTAssertEqual(tomorrow.unpaidCommission, 0)
  }

  func testOverpaymentsIncompleteTripsAndSeparateFeeInWithheldModeAreRejected() throws {
    for status in [TripStatus.completed, .cancelled] {
      let trip = try trip(status: status)
      let snapshot = LedgerSnapshot(
        trips: [trip], transactions: [],
        payments: [
          .init(tripID: trip.id, kind: .payout, amount: try VND(150_001), date: date)
        ])
      XCTAssertThrowsError(try LedgerSettlementReporting(snapshot: snapshot))
    }
    let trip = try trip()
    let snapshot = LedgerSnapshot(
      trips: [trip], transactions: [], settlements: [.init(tripID: trip.id, mode: .withheld)],
      payments: [.init(tripID: trip.id, kind: .commission, amount: try VND(1), date: date)])
    XCTAssertThrowsError(try LedgerSettlementReporting(snapshot: snapshot)) {
      XCTAssertEqual($0 as? LedgerSettlementError, .incompatibleCommissionMode(trip.id))
    }
  }

  func testMissingLinksDuplicatePaymentsAndInvalidCategoryAssignmentsAreRejected() throws {
    let trip = try trip()
    let event = TripPayment(tripID: trip.id, kind: .payout, amount: .zero, date: date)
    XCTAssertThrowsError(
      try LedgerSettlementReporting(
        snapshot: .init(
          trips: [trip], transactions: [], payments: [event, event])))
    XCTAssertThrowsError(
      try LedgerSettlementReporting(
        snapshot: .init(
          trips: [], transactions: [], payments: [event])))
    let expense = LedgerTransaction(
      id: UUID(), title: "Xăng", kind: .expense, amount: .zero, date: date)
    let incomeCategory = LedgerCategory(name: "Thưởng", kind: .income)
    XCTAssertThrowsError(
      try LedgerSettlementReporting(
        snapshot: .init(
          trips: [], transactions: [expense], categories: [incomeCategory],
          assignments: [
            .init(transactionID: expense.id, categoryID: incomeCategory.id)
          ])))
  }

  func testInlineTripExpenseAndStandalonePostingsAreCountedOnceInCash() throws {
    let original = try trip()
    let trip = Trip(
      id: original.id, start: original.start, destination: original.destination,
      startedAt: date, endedAt: date, platform: .grab, status: .completed,
      fare: original.fare, commission: original.commission, additionalExpense: try VND(10_000),
      tip: .zero, distanceKilometers: nil)
    let snapshot = LedgerSnapshot(
      trips: [trip],
      transactions: [
        .init(id: UUID(), title: "Thưởng", kind: .income, amount: try VND(20_000), date: date),
        .init(id: UUID(), title: "Xăng", kind: .expense, amount: try VND(40_000), date: date),
      ])
    let result = try LedgerSettlementReporting(snapshot: snapshot).report(
      in: .init(start: date, duration: 86_400))
    XCTAssertEqual(result.received, 20_000)
    XCTAssertEqual(result.spent, 50_000)
    XCTAssertEqual(result.receivable, 150_000)
    XCTAssertEqual(result.unpaidCommission, 30_000)
  }
}
