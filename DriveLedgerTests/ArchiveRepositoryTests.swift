import DriveLedgerDomain
import SwiftData
import XCTest

@testable import DriveLedger

final class ArchiveRepositoryTests: XCTestCase {
  private var directory: URL!
  private var storeURL: URL { directory.appendingPathComponent("ledger.store") }

  override func setUpWithError() throws {
    directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "DriveLedgerArchiveTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  }
  override func tearDownWithError() throws { try? FileManager.default.removeItem(at: directory) }

  func testReplacementRoundTripsLinkedVehicleExpenseWithoutDuplicates() async throws {
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let vehicle = LedgerVehicle(name: "Xe kiểm thử", odometerKilometers: 10)
    let expense = LedgerTransaction(
      id: UUID(), title: "Bảo dưỡng", kind: .expense, amount: try VND(100), date: Date())
    let replacement = LedgerSnapshot(
      trips: [], transactions: [expense], vehicles: [vehicle],
      transactionVehicles: [.init(transactionID: expense.id, vehicleID: vehicle.id)],
      maintenance: [.init(transactionID: expense.id, vehicleID: vehicle.id, odometerKilometers: 10)]
    )
    let decoded = try LedgerBackup.decode(LedgerBackup.encode(replacement))
    try await repository.replaceSnapshot(decoded, expected: .empty)
    let first = try await repository.load()
    try await repository.replaceSnapshot(decoded, expected: first)
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertEqual(stored.canonicalized(), replacement.canonicalized())
  }

  func testStaleRestoreIsRejectedBeforeMutation() async throws {
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let expected = try await repository.load()
    let transaction = LedgerTransaction(
      id: UUID(), title: "Khoản mới", kind: .income, amount: try VND(10), date: Date())
    try await repository.save(transaction: transaction, categoryID: nil)
    do {
      try await repository.replaceSnapshot(.empty, expected: expected)
      XCTFail("Expected stale snapshot rejection")
    } catch { XCTAssertEqual(error as? LedgerArchiveError, .staleSnapshot) }
    let unchanged = try await repository.load()
    XCTAssertEqual(unchanged.transactions, [transaction])
  }

  func testFailedRestoreRollsBackAllDeletionsOnAReadOnlyStore() async throws {
    let source = try DemoLedgerRepository(asOf: Date(timeIntervalSince1970: 1_800_000_000))
      .loadSnapshot()
    do {
      let writer = SwiftDataLedgerRepository(
        modelContainer: try LedgerStore.makeContainer(url: storeURL))
      try await writer.replaceSnapshot(source, expected: .empty)
    }
    let schema = Schema(versionedSchema: LedgerSchemaV3.self)
    let config = ModelConfiguration(
      schema: schema, url: storeURL, allowsSave: false, cloudKitDatabase: .none)
    let container = try ModelContainer(
      for: schema, migrationPlan: LedgerMigrationPlan.self, configurations: [config])
    let repository = SwiftDataLedgerRepository(modelContainer: container)
    do {
      try await repository.replaceSnapshot(.empty, expected: source)
      XCTFail("Expected the actual store save to fail")
    } catch { XCTAssertFalse(error is LedgerArchiveError) }
    let preserved = try await repository.load()
    XCTAssertEqual(preserved.canonicalized(), source.canonicalized())
  }
}
