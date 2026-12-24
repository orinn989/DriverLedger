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

  func testTripCreateUpdateDeleteIsDurableAndDeletionIsIdempotent() async throws {
    let source = try fixture()
    let trip = try XCTUnwrap(source.trips.first)
    let transaction = try XCTUnwrap(source.transactions.first)
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    try await repository.upsert(trips: [], transactions: [transaction])
    try await repository.save(trip: trip)
    var draft = TripDraft(trip: trip)
    draft.destination = "Điểm đã sửa"
    let edited = try draft.makeTrip()
    try await repository.save(trip: edited)
    let saved = try await repository.load()
    XCTAssertEqual(saved.trips, [edited])
    try await repository.deleteTrip(id: trip.id)
    try await repository.deleteTrip(id: trip.id)
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let remaining = try await reopened.load()
    XCTAssertTrue(remaining.trips.isEmpty)
    XCTAssertEqual(remaining.transactions, [transaction])
  }

  func testTripSaveRejectsAggregateOverflowBeforeChangingTheStore() async throws {
    let source = try fixture()
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let original = try XCTUnwrap(source.trips.first)
    try await repository.save(trip: original)
    var draft = TripDraft(trip: original)
    draft.id = UUID()
    draft.fare = String(Int64.max)
    draft.tip = "0"
    do {
      try await repository.save(trip: draft.makeTrip())
      XCTFail("Expected aggregate overflow")
    } catch {
      XCTAssertEqual(error as? LedgerError, .amountOverflow)
    }
    let unchanged = try await repository.load()
    XCTAssertEqual(unchanged.trips, [original])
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

  func testTransactionUpsertUpdatesAllFieldsWithoutDuplicating() async throws {
    let original = try XCTUnwrap(try fixture().transactions.first)
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    try await repository.upsert(trips: [], transactions: [original])
    let edited = LedgerTransaction(
      id: original.id, title: "Khoản thu đã sửa", kind: .income,
      amount: try VND(123_000), date: original.date.addingTimeInterval(3_600))
    try await repository.upsert(trips: [], transactions: [edited])

    let loaded = try await repository.load()
    XCTAssertEqual(loaded.transactions, [edited])
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let persisted = try await reopened.load()
    XCTAssertEqual(persisted.transactions, [edited])
  }

  func testDuplicateTransactionsRejectTheWholeBatchAndPreserveStoredRecords() async throws {
    let source = try fixture()
    let trip = try XCTUnwrap(source.trips.first)
    let transaction = try XCTUnwrap(source.transactions.first)
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    try await repository.upsert(trips: [trip], transactions: [])

    do {
      try await repository.upsert(
        trips: source.trips, transactions: [transaction, transaction])
      XCTFail("Expected a duplicate transaction error")
    } catch {
      XCTAssertEqual(error as? LedgerPersistenceError, .duplicateInput(transaction.id))
    }
    let loaded = try await repository.load()
    XCTAssertEqual(loaded, LedgerSnapshot(trips: [trip], transactions: []))
  }

  func testSaveFailureRollsBackUpdatesAndInsertsAndPreservesDiskData() async throws {
    let source = try fixture()
    let trip = try XCTUnwrap(source.trips.first)
    let transaction = try XCTUnwrap(source.transactions.first)
    let original = LedgerSnapshot(trips: [trip], transactions: [transaction])
    do {
      let writer = SwiftDataLedgerRepository(
        modelContainer: try LedgerStore.makeContainer(url: storeURL))
      try await writer.upsert(trips: original.trips, transactions: original.transactions)
    }

    let schema = Schema(versionedSchema: LedgerSchemaV1.self)
    let configuration = ModelConfiguration(
      schema: schema, url: storeURL, allowsSave: false, cloudKitDatabase: .none)
    let container = try ModelContainer(
      for: schema, migrationPlan: LedgerMigrationPlan.self, configurations: [configuration])
    let repository = SwiftDataLedgerRepository(modelContainer: container)
    let readable = try await repository.load()
    XCTAssertEqual(sorted(readable).0, sorted(original).0)
    XCTAssertEqual(sorted(readable).1, sorted(original).1)
    let editedTrip = Trip(
      id: trip.id, start: trip.start, destination: "Không được lưu",
      startedAt: trip.startedAt, endedAt: trip.endedAt, platform: trip.platform,
      status: trip.status, fare: try VND(999_000), commission: trip.commission,
      additionalExpense: trip.additionalExpense, tip: trip.tip,
      distanceKilometers: trip.distanceKilometers)
    let edited = LedgerTransaction(
      id: transaction.id, title: "Không được lưu", kind: .income,
      amount: try VND(999_000), date: transaction.date)

    do {
      try await repository.upsert(
        trips: [editedTrip] + source.trips.filter { $0.id != trip.id },
        transactions: [edited] + source.transactions.filter { $0.id != transaction.id })
      XCTFail("Expected the read-only store to reject the save")
    } catch {
      XCTAssertFalse(error is LedgerPersistenceError, "Must reach the actual persistence save")
    }

    let rolledBack = try await repository.load()
    XCTAssertEqual(sorted(rolledBack).0, sorted(original).0)
    XCTAssertEqual(sorted(rolledBack).1, sorted(original).1)
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let persisted = try await reopened.load()
    XCTAssertEqual(sorted(persisted).0, sorted(original).0)
    XCTAssertEqual(sorted(persisted).1, sorted(original).1)
  }

  func testInvalidTransactionCodesAndNegativeAmountsAreRejected() async throws {
    let transaction = try XCTUnwrap(try fixture().transactions.first)
    for invalidKind in [true, false] {
      let container = try LedgerStore.makeContainer(inMemory: true)
      let context = ModelContext(container)
      let record = TransactionRecord(transaction: transaction)
      if invalidKind {
        record.kindCode = "unknown"
      } else {
        record.amountVND = -1
      }
      context.insert(record)
      try context.save()

      do {
        _ = try await SwiftDataLedgerRepository(modelContainer: container).load()
        XCTFail("Expected an invalid transaction error")
      } catch {
        XCTAssertEqual(error as? LedgerPersistenceError, .invalidRecord(transaction.id))
      }
    }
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
