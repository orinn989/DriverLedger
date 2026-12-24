import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerVehicleTests: XCTestCase {
  private let date = Date(timeIntervalSince1970: 1_767_200_400)

  func testVehicleSnapshotKeepsLinkedPostingsAndMaintenanceIsNotCountedTwice() throws {
    let vehicle = LedgerVehicle(
      name: "Xe 1", plate: "test-01", odometerKilometers: 2_000, isArchived: true)
    let other = LedgerVehicle(name: "Xe 2")
    let expense = LedgerTransaction(
      id: UUID(), title: "Bảo dưỡng", kind: .expense, amount: try VND(100), date: date)
    let unrelated = LedgerTransaction(
      id: UUID(), title: "Chi khác", kind: .expense, amount: try VND(999), date: date)
    let snapshot = LedgerSnapshot(
      trips: [], transactions: [expense, unrelated], vehicles: [vehicle, other],
      transactionVehicles: [.init(transactionID: expense.id, vehicleID: vehicle.id)],
      maintenance: [
        .init(transactionID: expense.id, vehicleID: vehicle.id, odometerKilometers: 1_500)
      ])
    let selected = try LedgerVehicleValidation(snapshot: snapshot).snapshot(for: vehicle.id)
    XCTAssertEqual(selected.vehicles.first?.plate, "TEST-01")
    XCTAssertEqual(selected.transactions, [expense])
    XCTAssertEqual(selected.maintenance.count, 1)
    XCTAssertEqual(try LedgerReporting(snapshot: selected).allTimeSummary().operatingExpenses, 100)
  }

  func testMissingVehicleLinksDuplicateActivePlatesAndBackwardOdometerAreRejected() throws {
    let first = LedgerVehicle(name: "Xe 1", plate: "TEST", odometerKilometers: 3_000)
    let duplicate = LedgerVehicle(name: "Xe 2", plate: "test")
    XCTAssertThrowsError(
      try LedgerVehicleValidation(
        snapshot: .init(trips: [], transactions: [], vehicles: [first, duplicate])))
    XCTAssertThrowsError(
      try LedgerVehicleValidation(
        snapshot: .init(
          trips: [], transactions: [],
          tripVehicles: [.init(tripID: UUID(), vehicleID: UUID())])))
    let older = LedgerTransaction(
      id: UUID(), title: "Bảo dưỡng", kind: .expense, amount: .zero, date: date)
    let newer = LedgerTransaction(
      id: UUID(), title: "Bảo dưỡng", kind: .expense, amount: .zero,
      date: date.addingTimeInterval(86_400))
    let snapshot = LedgerSnapshot(
      trips: [], transactions: [older, newer], vehicles: [first],
      transactionVehicles: [
        .init(transactionID: older.id, vehicleID: first.id),
        .init(transactionID: newer.id, vehicleID: first.id),
      ],
      maintenance: [
        .init(transactionID: older.id, vehicleID: first.id, odometerKilometers: 2_000),
        .init(transactionID: newer.id, vehicleID: first.id, odometerKilometers: 1_000),
      ])
    XCTAssertThrowsError(try LedgerVehicleValidation(snapshot: snapshot))
  }

  func testDeadlineDaysUseVietnamCalendarAndInvalidDatesAreRejected() throws {
    let vehicle = LedgerVehicle(name: "Xe 1")
    let deadline = VehicleDeadline(
      vehicleID: vehicle.id, title: "Bảo hiểm", kind: .insurance,
      dueDate: date.addingTimeInterval(86_399))
    XCTAssertEqual(deadline.daysRemaining(asOf: date), 0)
    XCTAssertEqual(deadline.daysRemaining(asOf: date.addingTimeInterval(86_400)), -1)
    let bad = VehicleDeadline(vehicleID: vehicle.id, title: "", kind: .other, dueDate: date)
    XCTAssertThrowsError(
      try LedgerVehicleValidation(
        snapshot: .init(trips: [], transactions: [], vehicles: [vehicle], deadlines: [bad])))
  }
}
