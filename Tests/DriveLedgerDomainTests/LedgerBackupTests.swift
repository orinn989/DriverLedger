import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerBackupTests: XCTestCase {
  private let date = Date(timeIntervalSince1970: 1_800_000_000.125123)

  private func transaction(id: UUID = UUID(), amount: Int64 = 100, title: String = "Chi phí") throws
    -> LedgerTransaction
  {
    LedgerTransaction(id: id, title: title, kind: .expense, amount: try VND(amount), date: date)
  }

  private func trip() throws -> Trip {
    Trip(
      id: UUID(), start: "Điểm đón", destination: "Điểm đến", startedAt: date, endedAt: date,
      platform: .grab, status: .completed, fare: try VND(150_000), commission: try VND(30_000),
      additionalExpense: .zero, tip: .zero, distanceKilometers: 12.5)
  }

  func testRichBackupRoundTripsEveryRecordAndFractionalDateWithoutMoneyLoss() throws {
    let vehicle = LedgerVehicle(name: "Xe kiểm thử", plate: "TEST-01", odometerKilometers: 100)
    let trip = try trip()
    let transaction = try transaction(amount: 99_999_999_999)
    let category = LedgerCategory(name: "Bảo dưỡng", kind: .expense)
    let snapshot = LedgerSnapshot(
      trips: [trip], transactions: [transaction], categories: [category],
      assignments: [.init(transactionID: transaction.id, categoryID: category.id)],
      settlements: [.init(tripID: trip.id, mode: .withheld)],
      payments: [.init(tripID: trip.id, kind: .payout, amount: try VND(30_000), date: date)],
      vehicles: [vehicle], tripVehicles: [.init(tripID: trip.id, vehicleID: vehicle.id)],
      transactionVehicles: [.init(transactionID: transaction.id, vehicleID: vehicle.id)],
      maintenance: [
        .init(transactionID: transaction.id, vehicleID: vehicle.id, odometerKilometers: 50)
      ],
      deadlines: [.init(vehicleID: vehicle.id, title: "Bảo hiểm", kind: .insurance, dueDate: date)])
    let decoded = try LedgerBackup.decode(LedgerBackup.encode(snapshot, createdAt: date))
    XCTAssertEqual(decoded, snapshot.canonicalized())
    XCTAssertEqual(decoded.transactions.first?.date, date)
    XCTAssertEqual(decoded.transactions.first?.amount.amount, 99_999_999_999)
  }

  func testUnsupportedVersionMalformedInputAndNegativeMoneyAreRejected() throws {
    XCTAssertThrowsError(try LedgerBackup.decode(Data("{\"formatVersion\":99}".utf8))) {
      XCTAssertEqual($0 as? LedgerArchiveError, .unsupportedVersion)
    }
    XCTAssertThrowsError(try LedgerBackup.decode(Data("not-json".utf8)))
    let data = try LedgerBackup.encode(.init(trips: [], transactions: [transaction()]))
    var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var snapshot = try XCTUnwrap(json["snapshot"] as? [String: Any])
    var records = try XCTUnwrap(snapshot["transactions"] as? [[String: Any]])
    records[0]["amount"] = -1
    snapshot["transactions"] = records
    json["snapshot"] = snapshot
    XCTAssertThrowsError(try LedgerBackup.decode(JSONSerialization.data(withJSONObject: json))) {
      XCTAssertEqual($0 as? LedgerArchiveError, .invalidBackup)
    }
  }

  func testMaximumInt64MoneyAndOlderOptionalMetadataRemainReadable() throws {
    let original = LedgerSnapshot(trips: [], transactions: [try transaction(amount: Int64.max)])
    let data = try LedgerBackup.encode(original)
    XCTAssertEqual(try LedgerBackup.decode(data).transactions.first?.amount.amount, Int64.max)
    let empty = try LedgerBackup.encode(.empty)
    var json = try XCTUnwrap(JSONSerialization.jsonObject(with: empty) as? [String: Any])
    json.removeValue(forKey: "schemaVersion")
    json["snapshot"] = ["trips": [], "transactions": []]
    XCTAssertEqual(try LedgerBackup.decode(JSONSerialization.data(withJSONObject: json)), .empty)
    json["schemaVersion"] = 99
    XCTAssertThrowsError(try LedgerBackup.decode(JSONSerialization.data(withJSONObject: json))) {
      XCTAssertEqual($0 as? LedgerArchiveError, .unsupportedVersion)
    }
  }

  func testArchiveRejectsTextThatPersistenceWouldSilentlyNormalize() throws {
    let category = LedgerCategory(name: "Nhiên liệu", kind: .expense)
    let data = try LedgerBackup.encode(.init(trips: [], transactions: [], categories: [category]))
    var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var snapshot = try XCTUnwrap(json["snapshot"] as? [String: Any])
    var categories = try XCTUnwrap(snapshot["categories"] as? [[String: Any]])
    categories[0]["name"] = " Nhiên liệu "
    snapshot["categories"] = categories
    json["snapshot"] = snapshot
    XCTAssertThrowsError(try LedgerBackup.decode(JSONSerialization.data(withJSONObject: json))) {
      XCTAssertEqual($0 as? LedgerArchiveError, .invalidBackup)
    }
  }

  func testThreeWayMergeKeepsIndependentChangesAndIsDeterministic() throws {
    let original = try transaction()
    let edited = try transaction(id: original.id, amount: 200, title: "Đã sửa trên máy")
    let added = try transaction(amount: 50, title: "Khoản thêm từ xa")
    let base = LedgerSnapshot(trips: [], transactions: [original])
    let local = LedgerSnapshot(trips: [], transactions: [edited])
    let remote = LedgerSnapshot(trips: [], transactions: [original, added])
    let result = try LedgerReconciler.reconcile(base: base, local: local, remote: remote)
    XCTAssertTrue(result.conflicts.isEmpty)
    let merged = try XCTUnwrap(result.snapshot)
    XCTAssertEqual(Set(merged.transactions.map(\.id)), Set([original.id, added.id]))
    XCTAssertEqual(merged.transactions.first { $0.id == original.id }, edited)
    let reversed = try LedgerReconciler.reconcile(
      base: base, local: local,
      remote: remote.replacing(transactions: Array(remote.transactions.reversed())))
    XCTAssertEqual(reversed.snapshot, merged)
    XCTAssertEqual(try LedgerBackup.merging(current: merged, incoming: merged), merged)
  }

  func testConcurrentEditAndDeletionRequireAnExplicitChoice() throws {
    let original = try transaction()
    let local = try transaction(id: original.id, amount: 110)
    let remote = try transaction(id: original.id, amount: 120)
    let base = LedgerSnapshot(trips: [], transactions: [original])
    let left = LedgerSnapshot(trips: [], transactions: [local])
    let right = LedgerSnapshot(trips: [], transactions: [remote])
    let unresolved = try LedgerReconciler.reconcile(base: base, local: left, remote: right)
    XCTAssertNil(unresolved.snapshot)
    XCTAssertEqual(unresolved.conflicts.count, 1)
    let chosen = try LedgerReconciler.reconcile(
      base: base, local: left, remote: right, policy: .preferRemote)
    XCTAssertEqual(chosen.snapshot?.transactions, [remote])
    let deleted = try LedgerReconciler.reconcile(base: base, local: .empty, remote: base)
    XCTAssertTrue(deleted.snapshot?.transactions.isEmpty == true)
    let deleteVsEdit = try LedgerReconciler.reconcile(base: base, local: .empty, remote: right)
    XCTAssertNil(deleteVsEdit.snapshot)
    XCTAssertTrue(deleteVsEdit.conflicts.first?.localDeleted == true)
  }

  func testCrossRecordDeleteAndPaymentConflictNeverProducesAnInvalidLedger() throws {
    let trip = try trip()
    let base = LedgerSnapshot(trips: [trip], transactions: [])
    let remote = base.replacing(payments: [
      .init(tripID: trip.id, kind: .payout, amount: try VND(1), date: date)
    ])
    let result = try LedgerReconciler.reconcile(base: base, local: .empty, remote: remote)
    XCTAssertNil(result.snapshot)
    XCTAssertTrue(result.requiresWholeLedgerChoice)
  }
}
