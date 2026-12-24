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

  func testVersionTwoDiskStoreMigratesWithCategoriesAndPaymentsIntact() async throws {
    let trip = try XCTUnwrap(try fixture().trips.first)
    let category = LedgerCategory(name: "Nhiên liệu", kind: .expense)
    let payment = TripPayment(
      tripID: trip.id, kind: .payout, amount: try VND(1), date: trip.accountingDate)
    do {
      let schema = Schema(versionedSchema: LedgerSchemaV2.self)
      let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
      let container = try ModelContainer(for: schema, configurations: [configuration])
      let context = ModelContext(container)
      context.autosaveEnabled = false
      context.insert(TripRecord(trip: trip))
      context.insert(CategoryRecord(category: category))
      context.insert(PaymentRecord(payment: payment))
      try context.save()
    }
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await repository.load()
    XCTAssertEqual(stored.trips, [trip])
    XCTAssertEqual(stored.categories, [category])
    XCTAssertEqual(stored.payments, [payment])
    XCTAssertTrue(stored.vehicles.isEmpty)
  }

  func testVehicleMaintenanceExpenseIsAtomicDurableAndCountedOnce() async throws {
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let vehicle = LedgerVehicle(name: "Xe kiểm thử", plate: "TEST-01", odometerKilometers: 1_000)
    try await repository.save(vehicle: vehicle)
    let expense = LedgerTransaction(
      id: UUID(), title: "Bảo dưỡng", kind: .expense, amount: try VND(500_000), date: Date())
    try await repository.saveVehicleExpense(
      transaction: expense, vehicleID: vehicle.id, categoryID: nil,
      maintenanceOdometer: 1_500, notes: "Kiểm thử")
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertEqual(stored.transactions, [expense])
    XCTAssertEqual(stored.vehicles.first?.odometerKilometers, 1_500)
    XCTAssertEqual(stored.maintenance.first?.id, expense.id)
    let selected = try LedgerVehicleValidation(snapshot: stored).snapshot(for: vehicle.id)
    XCTAssertEqual(
      try LedgerReporting(snapshot: selected).allTimeSummary().operatingExpenses, 500_000)
    try await reopened.deleteTransaction(id: expense.id)
    let deleted = try await reopened.load()
    XCTAssertTrue(deleted.maintenance.isEmpty)
    XCTAssertTrue(deleted.transactionVehicles.isEmpty)
    XCTAssertEqual(deleted.vehicles.count, 1)
  }

  func testTripVehicleLinksDeadlinesAndArchiveSurviveReopening() async throws {
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let trip = try XCTUnwrap(try fixture().trips.first)
    let vehicle = LedgerVehicle(name: "Xe kiểm thử")
    try await repository.save(trip: trip)
    try await repository.save(vehicle: vehicle)
    try await repository.assignTrip(id: trip.id, vehicleID: vehicle.id)
    let deadline = VehicleDeadline(
      vehicleID: vehicle.id, title: "Bảo hiểm", kind: .insurance, dueDate: Date())
    try await repository.save(deadline: deadline)
    try await repository.save(vehicle: .init(id: vehicle.id, name: vehicle.name, isArchived: true))
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertTrue(stored.vehicles.first?.isArchived == true)
    XCTAssertEqual(stored.deadlines, [deadline])
    XCTAssertEqual(
      try LedgerVehicleValidation(snapshot: stored).snapshot(for: vehicle.id).trips, [trip])
    try await reopened.deleteTrip(id: trip.id)
    try await reopened.deleteDeadline(id: deadline.id)
    let deleted = try await reopened.load()
    XCTAssertTrue(deleted.tripVehicles.isEmpty)
    XCTAssertTrue(deleted.deadlines.isEmpty)
  }

  func testVersionOneDiskStoreMigratesWithoutLosingLedgerRecords() async throws {
    let source = try fixture()
    do {
      let schema = Schema(versionedSchema: LedgerSchemaV1.self)
      let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
      let container = try ModelContainer(for: schema, configurations: [configuration])
      let context = ModelContext(container)
      context.autosaveEnabled = false
      for trip in source.trips { context.insert(TripRecord(trip: trip)) }
      for transaction in source.transactions {
        context.insert(TransactionRecord(transaction: transaction))
      }
      try context.save()
    }
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let migrated = try await repository.load()
    XCTAssertEqual(sorted(migrated).0, sorted(source).0)
    XCTAssertEqual(sorted(migrated).1, sorted(source).1)
    XCTAssertTrue(migrated.categories.isEmpty)
    XCTAssertTrue(migrated.payments.isEmpty)
    let category = LedgerCategory(name: "Nhiên liệu", kind: .expense)
    try await repository.save(category: category)
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertEqual(stored.categories, [category])
  }

  func testCategoriesAndTransactionsRoundTripAndDeletingACategoryPreservesPostings() async throws {
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let category = LedgerCategory(name: "Nhiên liệu", kind: .expense)
    let transaction = LedgerTransaction(
      id: UUID(), title: "Đổ xăng", kind: .expense, amount: try VND(100_000), date: Date())
    try await repository.save(category: category)
    try await repository.save(transaction: transaction, categoryID: category.id)
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertEqual(stored.categories, [category])
    XCTAssertEqual(stored.transactions, [transaction])
    XCTAssertEqual(stored.assignments.first?.categoryID, category.id)
    try await reopened.deleteCategory(id: category.id)
    let uncategorized = try await reopened.load()
    XCTAssertTrue(uncategorized.categories.isEmpty)
    XCTAssertTrue(uncategorized.assignments.isEmpty)
    XCTAssertEqual(uncategorized.transactions, [transaction])
    try await reopened.deleteTransaction(id: transaction.id)
    let empty = try await reopened.load()
    XCTAssertTrue(empty.isEmpty)
  }

  func testSettlementPaymentsRejectOverpaymentAndCascadeWithTripDeletion() async throws {
    let trip = try XCTUnwrap(try fixture().trips.first)
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    try await repository.save(trip: trip)
    try await repository.save(settlement: .init(tripID: trip.id, mode: .withheld))
    let expected = trip.fare.amount + trip.tip.amount - trip.commission.amount
    let payment = TripPayment(
      tripID: trip.id, kind: .payout, amount: try VND(expected), date: trip.accountingDate)
    try await repository.save(payment: payment)
    try await repository.save(payment: payment)
    do {
      try await repository.save(
        payment: .init(
          tripID: trip.id, kind: .payout, amount: try VND(1), date: trip.accountingDate))
      XCTFail("Expected overpayment rejection")
    } catch {
      XCTAssertEqual(error as? LedgerSettlementError, .overpayment(trip.id))
    }
    let reopened = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    let stored = try await reopened.load()
    XCTAssertEqual(stored.payments, [payment])
    XCTAssertEqual(
      try LedgerSettlementReporting(snapshot: stored).balance(for: trip.id).receivable, 0)
    try await reopened.deleteTrip(id: trip.id)
    let deleted = try await reopened.load()
    XCTAssertTrue(deleted.trips.isEmpty)
    XCTAssertTrue(deleted.payments.isEmpty)
    XCTAssertTrue(deleted.settlements.isEmpty)
  }

  func testChangingPaidTripAmountOrModeCannotInvalidatePayments() async throws {
    let trip = try XCTUnwrap(try fixture().trips.first)
    let repository = SwiftDataLedgerRepository(
      modelContainer: try LedgerStore.makeContainer(url: storeURL))
    try await repository.save(trip: trip)
    try await repository.save(
      payment: .init(
        tripID: trip.id, kind: .payout, amount: trip.fare, date: trip.accountingDate))
    var draft = TripDraft(trip: trip)
    draft.fare = "1"
    do {
      try await repository.save(trip: draft.makeTrip())
      XCTFail("Expected a paid-trip edit to be rejected")
    } catch { XCTAssertEqual(error as? LedgerSettlementError, .overpayment(trip.id)) }
    do {
      try await repository.save(settlement: .init(tripID: trip.id, mode: .withheld))
      XCTFail("Expected an incompatible payout mode to be rejected")
    } catch { XCTAssertEqual(error as? LedgerSettlementError, .overpayment(trip.id)) }
    let unchanged = try await repository.load()
    XCTAssertEqual(unchanged.trips, [trip])
    XCTAssertTrue(unchanged.settlements.isEmpty)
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

    let schema = Schema(versionedSchema: LedgerSchemaV3.self)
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
    XCTAssertEqual(LedgerMigrationPlan.schemas.count, 3)
    XCTAssertEqual(LedgerSchemaV1.versionIdentifier, Schema.Version(1, 0, 0))
  }
}
