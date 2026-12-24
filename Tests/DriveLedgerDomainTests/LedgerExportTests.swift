import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerExportTests: XCTestCase {
  func testCSVQuotesUserInputNeutralizesFormulaAndUsesHalfOpenInterval() throws {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let snapshot = LedgerSnapshot(
      trips: [],
      transactions: [
        .init(
          id: UUID(), title: "=SUM(1,2)\n\"ghi chú\"", kind: .expense, amount: try VND(100_000),
          date: date),
        .init(
          id: UUID(), title: "Ngoài kỳ", kind: .income, amount: .zero,
          date: date.addingTimeInterval(86_400)),
      ])
    let csv = try LedgerCSV.export(snapshot: snapshot, in: .init(start: date, duration: 86_400))
    XCTAssertTrue(csv.hasPrefix("\u{FEFF}"))
    XCTAssertTrue(csv.contains("'=SUM(1,2)"))
    XCTAssertTrue(csv.contains("\"\"ghi chú\"\""))
    XCTAssertFalse(csv.contains("Ngoài kỳ"))
    XCTAssertTrue(csv.contains("100.000"))
  }

  func testDeadlineReminderUsesEightAMVietnamAndDoesNotScheduleHandledOrExpiredItems() throws {
    let calendar = LedgerCalendar.vietnam
    let now = Date(timeIntervalSince1970: 1_767_200_400)
    let deadline = VehicleDeadline(
      vehicleID: UUID(), title: "Bảo hiểm", kind: .insurance,
      dueDate: now.addingTimeInterval(10 * 86_400))
    let fire = try XCTUnwrap(DeadlineReminderPlan.fireDate(for: deadline, now: now))
    XCTAssertEqual(calendar.component(.hour, from: fire), 8)
    XCTAssertEqual(calendar.dateComponents([.day], from: now, to: fire).day, 3)
    XCTAssertNil(
      DeadlineReminderPlan.fireDate(
        for: deadline, now: deadline.dueDate.addingTimeInterval(2 * 86_400)))
    let handled = VehicleDeadline(
      vehicleID: deadline.vehicleID, title: deadline.title, kind: deadline.kind,
      dueDate: deadline.dueDate, isCompleted: true)
    XCTAssertNil(DeadlineReminderPlan.fireDate(for: handled, now: now))
  }
}
