import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerAnalyticsTests: XCTestCase {
  private let midnight = Date(timeIntervalSince1970: 1_767_200_400)

  func testLongReportChartBucketsReconcileAndKeepDifferentYearsDistinct() throws {
    let nextYear = try XCTUnwrap(
      LedgerCalendar.vietnam.date(byAdding: .year, value: 1, to: midnight))
    let end = try XCTUnwrap(LedgerCalendar.vietnam.date(byAdding: .year, value: 2, to: midnight))
    let snapshot = LedgerSnapshot(
      trips: [],
      transactions: [
        .init(id: UUID(), title: "Thu", kind: .income, amount: try VND(100), date: midnight),
        .init(id: UUID(), title: "Thu", kind: .income, amount: try VND(200), date: nextYear),
      ])
    let report = try LedgerReporting(snapshot: snapshot).report(
      in: .init(start: midnight, end: end))
    let buckets = try report.chartBuckets()
    XCTAssertEqual(report.chartGranularity, .month)
    XCTAssertEqual(buckets.count, 24)
    XCTAssertEqual(Set(buckets.map(\.date)).count, 24)
    XCTAssertEqual(buckets.reduce(0) { $0 + $1.grossRevenue }, report.summary.grossRevenue)
    XCTAssertEqual(buckets.filter { $0.grossRevenue > 0 }.map(\.grossRevenue), [100, 200])
  }

  func testExpandedPeriodsUseVietnamCalendarBoundariesAndPreviousCalendarPeriods() throws {
    let calendar = LedgerCalendar.vietnam
    let yesterday = try ReportPeriod.yesterday.interval(containing: midnight, calendar: calendar)
    XCTAssertEqual(yesterday.end, midnight)
    XCTAssertEqual(yesterday.duration, 86_400)
    let week = try ReportPeriod.thisWeek.interval(containing: midnight, calendar: calendar)
    XCTAssertEqual(week.start, midnight.addingTimeInterval(-3 * 86_400))
    XCTAssertEqual(week.duration, 7 * 86_400)
    let lastMonth = try ReportPeriod.lastMonth.interval(containing: midnight, calendar: calendar)
    XCTAssertEqual(lastMonth.end, midnight)
    XCTAssertEqual(lastMonth.duration, 31 * 86_400)
    let previousMonth = try ReportPeriod.thisMonth.previousInterval(
      containing: midnight, calendar: calendar)
    XCTAssertEqual(previousMonth, lastMonth)
    let seven = try ReportPeriod.lastSevenDays.interval(containing: midnight, calendar: calendar)
    let priorSeven = try ReportPeriod.lastSevenDays.previousInterval(
      containing: midnight, calendar: calendar)
    XCTAssertEqual(priorSeven.end, seven.start)
    XCTAssertEqual(priorSeven.duration, 7 * 86_400)
    let year = try ReportPeriod.thisYear.interval(containing: midnight, calendar: calendar)
    XCTAssertEqual(year.start, midnight)
    XCTAssertEqual(year.duration, 365 * 86_400)
  }

  func testCustomRangeIncludesTheWholeLastDayAndRejectsInvalidOrUnboundedRanges() throws {
    let range = try ReportDateRange(
      start: midnight.addingTimeInterval(3_600), endInclusive: midnight.addingTimeInterval(172_801))
    XCTAssertEqual(range.interval.start, midnight)
    XCTAssertEqual(range.interval.end, midnight.addingTimeInterval(3 * 86_400))
    XCTAssertThrowsError(
      try ReportDateRange(start: midnight, endInclusive: midnight.addingTimeInterval(-1)))
    XCTAssertThrowsError(try ReportDateRange(start: .distantPast, endInclusive: .distantFuture))
    XCTAssertThrowsError(
      try ReportDateRange(start: Date(timeIntervalSince1970: .nan), endInclusive: midnight))
  }

  func testPlatformAndCategoryBreakdownsReconcileWithThePeriodReport() throws {
    func trip(_ platform: TripPlatform, fare: Int64, status: TripStatus = .completed) throws -> Trip
    {
      Trip(
        id: UUID(), start: "A", destination: "B", startedAt: midnight, endedAt: midnight,
        platform: platform, status: status, fare: try VND(fare), commission: try VND(10),
        additionalExpense: try VND(5), tip: try VND(20), distanceKilometers: 1)
    }
    let expense = LedgerTransaction(
      id: UUID(), title: "Xăng", kind: .expense, amount: try VND(50), date: midnight)
    let income = LedgerTransaction(
      id: UUID(), title: "Thưởng", kind: .income, amount: try VND(30), date: midnight)
    let category = LedgerCategory(name: "Nhiên liệu", kind: .expense)
    let snapshot = try LedgerSnapshot(
      trips: [
        trip(.grab, fare: 100), trip(.independent, fare: 200),
        trip(.be, fare: 999, status: .cancelled),
      ],
      transactions: [expense, income], categories: [category],
      assignments: [.init(transactionID: expense.id, categoryID: category.id)])
    let interval = DateInterval(start: midnight, duration: 86_400)
    let analytics = try LedgerAnalytics(snapshot: snapshot)
    let platforms = try analytics.platforms(in: interval)
    let categories = try analytics.categories(in: interval)
    let report = try LedgerReporting(snapshot: snapshot).report(in: interval)
    XCTAssertEqual(platforms.map(\.id), [.independent, .grab])
    XCTAssertEqual(
      platforms.reduce(0) { $0 + $1.summary.grossRevenue } + income.amount.amount,
      report.summary.grossRevenue)
    XCTAssertEqual(
      platforms.reduce(0) { $0 + $1.summary.operatingExpenses } + expense.amount.amount,
      report.summary.operatingExpenses)
    XCTAssertEqual(categories.first { $0.categoryID == category.id }?.amount, 50)
    XCTAssertEqual(categories.first { $0.categoryID == nil }?.amount, 30)
  }

  func testProfitComparisonNeverOverflowsSignedDong() {
    XCTAssertEqual(LedgerAnalytics.profitChange(current: 100, previous: 80), 20)
    XCTAssertEqual(LedgerAnalytics.profitChange(current: -50, previous: -100), 50)
    XCTAssertNil(LedgerAnalytics.profitChange(current: Int64.max, previous: -Int64.max))
    XCTAssertNil(LedgerAnalytics.profitChange(current: -Int64.max, previous: Int64.max))
  }
}
