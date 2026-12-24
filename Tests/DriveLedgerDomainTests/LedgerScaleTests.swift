import Foundation
import XCTest

@testable import DriveLedgerDomain

final class LedgerScaleTests: XCTestCase {
  func testTenThousandTripsReconcileAcrossReportsBackupAndMerge() throws {
    let start = Date(timeIntervalSince1970: 1_767_225_600)
    let interval = DateInterval(start: start, duration: 365 * 86_400)
    let trips = try (0..<10_000).map { index in
      Trip(
        id: UUID(), start: "Điểm đón \(index)", destination: "Điểm đến",
        startedAt: start.addingTimeInterval(Double(index % 365) * 86_400),
        endedAt: start.addingTimeInterval(Double(index % 365) * 86_400 + 600),
        platform: .independent, status: index.isMultiple(of: 5) ? .cancelled : .completed,
        fare: try VND(100_000), commission: try VND(10_000), additionalExpense: .zero,
        tip: .zero, distanceKilometers: 10)
    }
    let snapshot = LedgerSnapshot(trips: trips, transactions: [])
    let report = try LedgerReporting(snapshot: snapshot).report(in: interval)
    XCTAssertEqual(report.summary.completedTrips, 8_000)
    XCTAssertEqual(report.summary.grossRevenue, 800_000_000)
    XCTAssertEqual(report.summary.profit, 720_000_000)
    let buckets = try report.chartBuckets()
    XCTAssertLessThanOrEqual(buckets.count, 54)
    XCTAssertEqual(buckets.reduce(Int64(0)) { $0 + $1.grossRevenue }, 800_000_000)
    XCTAssertEqual(buckets.reduce(Int64(0)) { $0 + $1.totalCosts }, 80_000_000)
    let restored = try LedgerBackup.decode(LedgerBackup.encode(snapshot))
    XCTAssertEqual(restored, snapshot.canonicalized())
    let reconciliation = try LedgerReconciler.reconcile(
      base: snapshot, local: restored, remote: snapshot)
    XCTAssertEqual(reconciliation.snapshot, restored)
    XCTAssertTrue(reconciliation.conflicts.isEmpty)
  }
}
