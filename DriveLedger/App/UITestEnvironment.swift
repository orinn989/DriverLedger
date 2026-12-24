#if DEBUG
  import DriveLedgerDomain
  import Foundation

  extension AppEnvironment {
    /// Explicit UI-test launch configuration; never seeds the production store.
    static func uiTest(storeID: UUID) -> Self {
      let asOf = Date(timeIntervalSince1970: 1_800_000_000)
      return Self(
        local: UITestLedgerRepository(storeID: storeID, asOf: asOf),
        demo: { DemoLedgerRepository(asOf: $0) }, now: { asOf })
    }
  }

  private actor UITestLedgerRepository: LedgerRepository {
    let storeID: UUID
    let asOf: Date

    init(storeID: UUID, asOf: Date) {
      self.storeID = storeID
      self.asOf = asOf
    }

    func load() async throws -> LedgerSnapshot {
      let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
        "DriveLedgerUITests-\(storeID.uuidString)", isDirectory: true)
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let url = directory.appendingPathComponent("ledger.store")
      if !FileManager.default.fileExists(atPath: url.path) {
        try await seedStore(at: url)
      }
      // Always reopen from disk, including after the test terminates and relaunches the app.
      let repository = SwiftDataLedgerRepository(
        modelContainer: try LedgerStore.makeContainer(url: url))
      return try await repository.load()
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
