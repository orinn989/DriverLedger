#if DEBUG
  import DriveLedgerDomain
  import Foundation
  import SwiftUI

  struct UITestPresentation: ViewModifier {
    func body(content: Content) -> some View {
      let values = ProcessInfo.processInfo.environment
      if let id = values["DRIVELEDGER_UI_TEST_STORE_ID"], UUID(uuidString: id) != nil {
        content
          .preferredColorScheme(values["DRIVELEDGER_UI_TEST_APPEARANCE"] == "dark" ? .dark : .light)
          .environment(
            \.dynamicTypeSize,
            values["DRIVELEDGER_UI_TEST_LARGE_TEXT"] == "1" ? .accessibility5 : .large)
      } else {
        content
      }
    }
  }

  extension AppEnvironment {
    /// Explicit UI-test launch configuration; never seeds the production store.
    static func uiTest(storeID: UUID) -> Self {
      let asOf = Date(timeIntervalSince1970: 1_800_000_000)
      return Self(
        local: UITestLedgerRepository(storeID: storeID, asOf: asOf),
        demo: { DemoLedgerRepository(asOf: $0) }, now: { asOf })
    }
  }

  private actor UITestLedgerRepository: LedgerVehicleRepository {
    let storeID: UUID
    let asOf: Date

    init(storeID: UUID, asOf: Date) {
      self.storeID = storeID
      self.asOf = asOf
    }

    func load() async throws -> LedgerSnapshot {
      try await repository().load()
    }

    func save(trip: Trip) async throws {
      try await repository().save(trip: trip)
    }

    func deleteTrip(id: UUID) async throws {
      try await repository().deleteTrip(id: id)
    }

    func save(transaction: LedgerTransaction, categoryID: UUID?) async throws {
      try await repository().save(transaction: transaction, categoryID: categoryID)
    }

    func deleteTransaction(id: UUID) async throws {
      try await repository().deleteTransaction(id: id)
    }
    func save(category: LedgerCategory) async throws {
      try await repository().save(category: category)
    }
    func deleteCategory(id: UUID) async throws { try await repository().deleteCategory(id: id) }
    func save(settlement: TripSettlement) async throws {
      try await repository().save(settlement: settlement)
    }
    func save(payment: TripPayment) async throws { try await repository().save(payment: payment) }
    func deletePayment(id: UUID) async throws { try await repository().deletePayment(id: id) }
    func save(vehicle: LedgerVehicle) async throws { try await repository().save(vehicle: vehicle) }
    func assignTrip(id: UUID, vehicleID: UUID?) async throws {
      try await repository().assignTrip(id: id, vehicleID: vehicleID)
    }
    func saveVehicleExpense(
      transaction: LedgerTransaction, vehicleID: UUID, categoryID: UUID?,
      maintenanceOdometer: Int64?, notes: String
    ) async throws {
      try await repository().saveVehicleExpense(
        transaction: transaction, vehicleID: vehicleID,
        categoryID: categoryID, maintenanceOdometer: maintenanceOdometer, notes: notes)
    }
    func save(deadline: VehicleDeadline) async throws {
      try await repository().save(deadline: deadline)
    }
    func deleteDeadline(id: UUID) async throws { try await repository().deleteDeadline(id: id) }

    private func repository() async throws -> SwiftDataLedgerRepository {
      let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
        "DriveLedgerUITests-\(storeID.uuidString)", isDirectory: true)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let url = directory.appendingPathComponent("ledger.store")
      if !FileManager.default.fileExists(atPath: url.path) {
        try await seedStore(at: url)
      }
      // Always reopen from disk, including after the test terminates and relaunches the app.
      return SwiftDataLedgerRepository(
        modelContainer: try LedgerStore.makeContainer(url: url))
    }

    private func seedStore(at url: URL) async throws {
      let trip = Trip(
        id: UUID(), start: "Điểm đón kiểm thử", destination: "Điểm đến kiểm thử",
        startedAt: asOf.addingTimeInterval(-3_600), endedAt: asOf,
        platform: .independent, status: .completed,
        fare: try VND(240_000), commission: try VND(48_000),
        additionalExpense: try VND(12_000), tip: try VND(10_000), distanceKilometers: 12)
      let transactions = [
        LedgerTransaction(
          id: UUID(), title: "Khoản thu kiểm thử", kind: .income,
          amount: try VND(50_000), date: asOf),
        LedgerTransaction(
          id: UUID(), title: "Chi phí kiểm thử", kind: .expense,
          amount: try VND(40_000), date: asOf),
      ]
      let repository = SwiftDataLedgerRepository(
        modelContainer: try LedgerStore.makeContainer(url: url))
      try await repository.upsert(trips: [trip], transactions: transactions)
    }
  }
#endif
