import DriveLedgerDomain
import SwiftData
import XCTest

@testable import DriveLedger

final class LedgerRepositoryTests: XCTestCase {
  private var directory: URL!

  override func setUpWithError() throws {
    directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("DriveLedgerTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: directory)
  }

  private var storeURL: URL { directory.appendingPathComponent("ledger.store") }

  private func fixture() throws -> LedgerSnapshot {
    try DemoLedgerRepository(asOf: Date(timeIntervalSince1970: 1_800_000_000)).loadSnapshot()
  }

  private func sorted(_ snapshot: LedgerSnapshot) -> ([Trip], [LedgerTransaction]) {
    (
      snapshot.trips.sorted { $0.id.uuidString < $1.id.uuidString },
      snapshot.transactions.sorted { $0.id.uuidString < $1.id.uuidString }
    )
  }

  func testFirstLaunchStoreIsEmpty() async throws {
    let container = try LedgerStore.makeContainer(url: storeURL)
    let snapshot = try await SwiftDataLedgerRepository(modelContainer: container).load()
    XCTAssertTrue(snapshot.isEmpty)
  }

  func testRecordsRoundTripThroughDiskAfterReopening() async throws {
    let expected = try fixture()
    do {
      let container = try LedgerStore.makeContainer(url: storeURL)
      let repository = SwiftDataLedgerRepository(modelContainer: container)
      try await repository.upsert(trips: expected.trips, transactions: expected.transactions)
    }

    let reopened = try LedgerStore.makeContainer(url: storeURL)
    let loaded = try await SwiftDataLedgerRepository(modelContainer: reopened).load()
    XCTAssertEqual(sorted(loaded).0, sorted(expected).0)
    XCTAssertEqual(sorted(loaded).1, sorted(expected).1)
  }

  func testUpsertUpdatesExistingRecordsWithoutDuplicating() async throws {
    let snapshot = try fixture()
    let trip = try XCTUnwrap(snapshot.trips.first)
    let container = try LedgerStore.makeContainer(url: storeURL)
    let repository = SwiftDataLedgerRepository(modelContainer: container)
    try await repository.upsert(trips: [trip], transactions: [])

    let edited = Trip(
      id: trip.id, start: trip.start, destination: "Điểm mới", startedAt: trip.startedAt,
      endedAt: trip.endedAt, platform: trip.platform, status: trip.status,
      fare: try VND(999_000), commission: trip.commission,
      additionalExpense: trip.additionalExpense, tip: trip.tip,
      distanceKilometers: trip.distanceKilometers
    )
    try await repository.upsert(trips: [edited], transactions: [])

    let loaded = try await repository.load()
    XCTAssertEqual(loaded.trips, [edited])
  }

  func testDuplicateInputIsRejectedAndNothingIsSaved() async throws {
    let snapshot = try fixture()
    let trip = try XCTUnwrap(snapshot.trips.first)
    let container = try LedgerStore.makeContainer(url: storeURL)
    let repository = SwiftDataLedgerRepository(modelContainer: container)

    do {
      try await repository.upsert(trips: [trip, trip], transactions: [])
      XCTFail("Expected a duplicate input error")
    } catch {
      XCTAssertEqual(error as? LedgerPersistenceError, .duplicateInput(trip.id))
    }
    let loaded = try await repository.load()
    XCTAssertTrue(loaded.isEmpty)
  }

  func testInvalidStoredRecordSurfacesAnErrorInsteadOfBeingHidden() async throws {
    let trip = try XCTUnwrap(try fixture().trips.first)
    let container = try LedgerStore.makeContainer(url: storeURL)
    let record = TripRecord(trip: trip)
    record.statusCode = "unknown"
    let context = ModelContext(container)
    context.insert(record)
    try context.save()

    let repository = SwiftDataLedgerRepository(modelContainer: container)
    do {
      _ = try await repository.load()
      XCTFail("Expected an invalid record error")
    } catch {
      XCTAssertEqual(error as? LedgerPersistenceError, .invalidRecord(trip.id))
    }
  }

  func testStoredRecordsProduceTheSameReportsAsTheSourceSnapshot() async throws {
    let source = try fixture()
    let asOf = Date(timeIntervalSince1970: 1_800_000_000)
    let container = try LedgerStore.makeContainer(url: storeURL)
    let repository = SwiftDataLedgerRepository(modelContainer: container)
    try await repository.upsert(trips: source.trips, transactions: source.transactions)

    let stored = try LedgerPresentation(snapshot: try await repository.load(), asOf: asOf)
    let original = try LedgerPresentation(snapshot: source, asOf: asOf)
    for period in ReportPeriod.allCases {
      XCTAssertEqual(stored.report(for: period), original.report(for: period))
    }
  }

  func testUnavailableRepositoryFailsReadsAndMigrationPlanStartsAtVersionOne() async throws {
    do {
      _ = try await UnavailableLedgerRepository().load()
      XCTFail("Expected the unavailable store error")
    } catch {
      XCTAssertTrue(error is LedgerStoreError)
    }
    XCTAssertEqual(LedgerMigrationPlan.schemas.count, 1)
    XCTAssertEqual(LedgerSchemaV1.versionIdentifier, Schema.Version(1, 0, 0))
  }
}
