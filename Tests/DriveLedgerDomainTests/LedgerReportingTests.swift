import DriveLedgerDomain
import Foundation
import XCTest

final class LedgerReportingTests: XCTestCase {
  private let midnight = Date(timeIntervalSince1970: 1_767_200_400)  // 2026-01-01 00:00 ICT

  func testDistanceAggregationIsDeterministicForDifferentRepositoryFetchOrders() throws {
    let trips = try [19.5, 13.4, 15.2].map { try makeTrip(distance: $0) }
    let original = try today(trips: trips)
    let reversed = try today(trips: Array(trips.reversed()))
    XCTAssertEqual(original, reversed)
  }

  func testAllTimeSummaryReconcilesAcrossDatesAndRejectsAggregateOverflow() throws {
    let entries = [
      try transaction(200, kind: .income, date: .distantPast),
      try transaction(50, kind: .expense, date: .distantFuture),
    ]
    let reporting = try LedgerReporting(snapshot: .init(trips: [], transactions: entries))
    XCTAssertEqual(try reporting.allTimeSummary().profit, 150)
    let overflowing = try LedgerReporting(
      snapshot: .init(
        trips: [],
        transactions: [
          try transaction(Int64.max, kind: .income, date: .distantPast),
          try transaction(1, kind: .income, date: .distantFuture),
        ]))
    XCTAssertThrowsError(try overflowing.allTimeSummary()) {
      XCTAssertEqual($0 as? LedgerError, .amountOverflow)
    }
  }

  func testTripIncomeExpensesAndCommissionReconcileOnce() throws {
    let trip = try makeTrip(
      fare: 150_000, commission: 30_000, additionalExpense: 10_000, tip: 5_000)
    let bonus = try transaction(20_000, kind: .income)
    let fuel = try transaction(40_000, kind: .expense)
    let summary = try today(trips: [trip], transactions: [bonus, fuel]).summary

    XCTAssertEqual(summary.grossRevenue, 175_000)
    XCTAssertEqual(summary.operatingExpenses, 50_000)
    XCTAssertEqual(summary.commission, 30_000)
    XCTAssertEqual(summary.totalCosts, 80_000)
    XCTAssertEqual(summary.profit, 95_000)
    XCTAssertEqual(summary.completedTrips, 1)
    XCTAssertEqual(summary.averageTripRevenue, 155_000)
    XCTAssertEqual(summary.averageProfitPerTrip, 95_000)
    XCTAssertEqual(summary.distanceKilometers, 8.5)
    XCTAssertTrue(summary.hasRecordedDistance)
  }

  func testCancelledPendingAndInProgressTripsContributeNothing() throws {
    let trips = try [TripStatus.cancelled, .pending, .inProgress].map {
      try makeTrip(
        status: $0, fare: 500_000, commission: 100_000, additionalExpense: 5_000, tip: 1_000)
    }
    let summary = try today(trips: trips).summary
    XCTAssertEqual(summary.grossRevenue, 0)
    XCTAssertEqual(summary.totalCosts, 0)
    XCTAssertEqual(summary.completedTrips, 0)
    XCTAssertNil(summary.averageTripRevenue)
    XCTAssertNil(summary.averageProfitPerTrip)
    XCTAssertFalse(summary.hasRecordedDistance)
  }

  func testZeroFareAndAbsentDistanceAreValid() throws {
    let trip = try makeTrip(fare: 0, distance: nil)
    let summary = try today(trips: [trip]).summary
    XCTAssertEqual(summary.grossRevenue, 0)
    XCTAssertEqual(summary.completedTrips, 1)
    XCTAssertEqual(summary.averageTripRevenue, 0)
    XCTAssertEqual(summary.averageProfitPerTrip, 0)
    XCTAssertFalse(summary.hasRecordedDistance)
  }

  func testAnExplicitZeroDistanceCountsAsRecorded() throws {
    let summary = try today(trips: [makeTrip(distance: 0)]).summary
    XCTAssertTrue(summary.hasRecordedDistance)
    XCTAssertEqual(summary.distanceKilometers, 0)
  }

  func testExpenseOnlyPeriodCanHaveNegativeProfit() throws {
    let summary = try today(transactions: [transaction(Int64.max, kind: .expense)]).summary
    XCTAssertEqual(summary.profit, -Int64.max)
    XCTAssertNil(summary.averageProfitPerTrip)
  }

  func testLargeAmountsRemainExactAndRevenueOverflowThrows() throws {
    let large = try transaction(Int64.max - 2, kind: .income)
    let small = try transaction(1, kind: .income)
    XCTAssertEqual(try today(transactions: [large, small]).summary.grossRevenue, Int64.max - 1)

    let excess = try transaction(3, kind: .income)
    XCTAssertThrowsError(try today(transactions: [large, excess])) {
      XCTAssertEqual($0 as? LedgerError, .amountOverflow)
    }
  }

  func testCombinedExpensesAndCommissionOverflowThrows() throws {
    let trip = try makeTrip(commission: 1)
    let operatingExpense = try transaction(Int64.max, kind: .expense)
    XCTAssertThrowsError(try today(trips: [trip], transactions: [operatingExpense])) {
      XCTAssertEqual($0 as? LedgerError, .amountOverflow)
    }
  }

  func testInvalidDistanceIsReported() throws {
    for distance in [-1.0, .infinity, .nan] {
      let trip = try makeTrip(distance: distance)
      XCTAssertThrowsError(try today(trips: [trip])) {
        XCTAssertEqual($0 as? LedgerError, .invalidDistance)
      }
    }
  }

  func testDuplicateIdentitiesAreRejectedBeforeAggregation() throws {
    let trip = try makeTrip()
    let expense = try transaction(100, kind: .expense)
    XCTAssertThrowsError(try today(trips: [trip, trip])) {
      XCTAssertEqual($0 as? LedgerError, .duplicateTrip(trip.id))
    }
    XCTAssertThrowsError(try today(transactions: [expense, expense])) {
      XCTAssertEqual($0 as? LedgerError, .duplicateTransaction(expense.id))
    }
  }

  func testVietnamDayIsHalfOpenAndUsesCompletionTime() throws {
    let priorDay = midnight.addingTimeInterval(-1)
    let nextDay = midnight.addingTimeInterval(86_400)
    let trips = [
      try makeTrip(start: priorDay, end: midnight, fare: 100),
      try makeTrip(start: midnight, end: nextDay, fare: 200),
      try makeTrip(start: midnight.addingTimeInterval(1), fare: 400),
    ]
    let entries = [
      try transaction(5, kind: .income, date: priorDay),
      try transaction(10, kind: .income, date: midnight),
      try transaction(20, kind: .income, date: nextDay),
    ]

    let report = try today(trips: trips, transactions: entries)
    XCTAssertEqual(report.days.map(\.date), [midnight])
    XCTAssertEqual(report.summary.grossRevenue, 510)
    XCTAssertEqual(report.summary.completedTrips, 2)
    XCTAssertEqual(report.days.first?.summary, report.summary)
  }

  func testDailyBucketsReconcileWithSevenDaySummary() throws {
    let entries = [
      try transaction(100, kind: .income, date: midnight),
      try transaction(25, kind: .expense, date: midnight.addingTimeInterval(-172_800)),
      try transaction(999, kind: .income, date: midnight.addingTimeInterval(-604_800)),
    ]
    let reporting = try LedgerReporting(snapshot: .init(trips: [], transactions: entries))
    let interval = try ReportPeriod.lastSevenDays.interval(
      containing: midnight, calendar: LedgerCalendar.vietnam)
    let report = try reporting.report(in: interval)

    XCTAssertEqual(report.days.count, 7)
    XCTAssertEqual(report.days.map(\.summary.grossRevenue), [0, 0, 0, 0, 0, 0, 100])
    XCTAssertEqual(report.days.map(\.summary.totalCosts), [0, 0, 0, 0, 25, 0, 0])
    XCTAssertEqual(report.days.reduce(0) { $0 + $1.summary.profit }, report.summary.profit)
  }

  func testMonthUsesCalendarBoundariesAcrossYear() throws {
    let january = try ReportPeriod.thisMonth.interval(
      containing: midnight, calendar: LedgerCalendar.vietnam)
    let december = try ReportPeriod.thisMonth.interval(
      containing: midnight.addingTimeInterval(-1), calendar: LedgerCalendar.vietnam
    )
    XCTAssertEqual(january.start, midnight)
    XCTAssertEqual(december.end, midnight)
    XCTAssertEqual(january.duration, 31 * 86_400)
  }

  private func today(trips: [Trip] = [], transactions: [LedgerTransaction] = []) throws
    -> LedgerReport
  {
    let reporting = try LedgerReporting(snapshot: .init(trips: trips, transactions: transactions))
    let interval = try ReportPeriod.today.interval(
      containing: midnight, calendar: LedgerCalendar.vietnam)
    return try reporting.report(in: interval)
  }

  private func makeTrip(
    status: TripStatus = .completed, start: Date? = nil, end: Date? = nil,
    fare: Int64 = 100_000, commission: Int64 = 0, additionalExpense: Int64 = 0,
    tip: Int64 = 0, distance: Double? = 8.5
  ) throws -> Trip {
    Trip(
      id: UUID(), start: "A", destination: "B", startedAt: start ?? midnight, endedAt: end,
      platform: .grab, status: status, fare: try VND(fare), commission: try VND(commission),
      additionalExpense: try VND(additionalExpense), tip: try VND(tip), distanceKilometers: distance
    )
  }

  private func transaction(_ amount: Int64, kind: TransactionKind, date: Date? = nil) throws
    -> LedgerTransaction
  {
    LedgerTransaction(
      id: UUID(), title: "Khoản mẫu", kind: kind, amount: try VND(amount), date: date ?? midnight)
  }
}
