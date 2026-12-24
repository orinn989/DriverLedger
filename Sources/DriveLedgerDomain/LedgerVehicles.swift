import Foundation

/// The amount and date belong to the genuine expense transaction with this same UUID.

public struct LedgerVehicle: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let name: String
  public let plate: String
  public let odometerKilometers: Int64
  public let isArchived: Bool

  public init(
    id: UUID = UUID(), name: String, plate: String = "", odometerKilometers: Int64 = 0,
    isArchived: Bool = false
  ) {
    self.id = id
    self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    self.plate = plate.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    self.odometerKilometers = odometerKilometers
    self.isArchived = isArchived
  }
}
public struct TripVehicleAssignment: Identifiable, Equatable, Sendable, Codable {
  public var id: UUID { tripID }
  public let tripID: UUID
  public let vehicleID: UUID

  public init(tripID: UUID, vehicleID: UUID) {
    self.tripID = tripID
    self.vehicleID = vehicleID
  }
}
public struct TransactionVehicleAssignment: Identifiable, Equatable, Sendable, Codable {
  public var id: UUID { transactionID }
  public let transactionID: UUID
  public let vehicleID: UUID

  public init(transactionID: UUID, vehicleID: UUID) {
    self.transactionID = transactionID
    self.vehicleID = vehicleID
  }
}
public struct MaintenanceEntry: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let vehicleID: UUID
  public let odometerKilometers: Int64
  public let notes: String

  public init(transactionID: UUID, vehicleID: UUID, odometerKilometers: Int64, notes: String = "") {
    id = transactionID
    self.vehicleID = vehicleID
    self.odometerKilometers = odometerKilometers
    self.notes = notes
  }
}
public enum VehicleDeadlineKind: String, CaseIterable, Sendable, Codable {
  case registration, insurance, inspection, maintenance, other
}
public struct VehicleDeadline: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let vehicleID: UUID
  public let title: String
  public let kind: VehicleDeadlineKind
  public let dueDate: Date
  public let isCompleted: Bool

  public init(
    id: UUID = UUID(), vehicleID: UUID, title: String, kind: VehicleDeadlineKind,
    dueDate: Date, isCompleted: Bool = false
  ) {
    self.id = id
    self.vehicleID = vehicleID
    self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    self.kind = kind
    self.dueDate = dueDate
    self.isCompleted = isCompleted
  }

  public func daysRemaining(asOf: Date, calendar: Calendar = LedgerCalendar.vietnam) -> Int? {
    guard asOf.timeIntervalSince1970.isFinite, dueDate.timeIntervalSince1970.isFinite,
      asOf >= .distantPast, asOf <= .distantFuture,
      dueDate >= .distantPast, dueDate <= .distantFuture
    else { return nil }
    return calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: asOf),
      to: calendar.startOfDay(for: dueDate)
    ).day
  }
}
public enum LedgerVehicleError: Error, Equatable, Sendable {
  case invalidVehicle(UUID)
  case missingVehicle(UUID)
  case invalidAssignment(UUID)
  case invalidMaintenance(UUID)
  case invalidDeadline(UUID)
}
public struct LedgerVehicleValidation: Sendable {
  private let snapshot: LedgerSnapshot

  public init(snapshot: LedgerSnapshot) throws {
    _ = try LedgerSettlementReporting(snapshot: snapshot)
    self.snapshot = snapshot
    for ids in [
      snapshot.vehicles.map(\.id), snapshot.tripVehicles.map(\.id),
      snapshot.transactionVehicles.map(\.id), snapshot.maintenance.map(\.id),
      snapshot.deadlines.map(\.id),
    ] {
      var seen = Set<UUID>()
      for id in ids where !seen.insert(id).inserted {
        throw LedgerSettlementError.duplicateIdentity(id)
      }
    }
    let vehicles = Dictionary(uniqueKeysWithValues: snapshot.vehicles.map { ($0.id, $0) })
    let trips = Set(snapshot.trips.map(\.id))
    let transactions = Dictionary(uniqueKeysWithValues: snapshot.transactions.map { ($0.id, $0) })
    let transactionVehicles = Dictionary(
      uniqueKeysWithValues: snapshot.transactionVehicles.map { ($0.id, $0.vehicleID) })
    for vehicle in snapshot.vehicles where vehicle.name.isEmpty || vehicle.odometerKilometers < 0 {
      throw LedgerVehicleError.invalidVehicle(vehicle.id)
    }
    var activePlates = Set<String>()
    for vehicle in snapshot.vehicles where !vehicle.isArchived && !vehicle.plate.isEmpty {
      guard activePlates.insert(vehicle.plate).inserted else {
        throw LedgerVehicleError.invalidVehicle(vehicle.id)
      }
    }
    for link in snapshot.tripVehicles {
      guard vehicles[link.vehicleID] != nil, trips.contains(link.tripID) else {
        throw LedgerVehicleError.invalidAssignment(link.id)
      }
    }
    for link in snapshot.transactionVehicles {
      guard vehicles[link.vehicleID] != nil, transactions[link.transactionID] != nil else {
        throw LedgerVehicleError.invalidAssignment(link.id)
      }
    }
    for entry in snapshot.maintenance {
      guard let vehicle = vehicles[entry.vehicleID], let transaction = transactions[entry.id],
        transaction.kind == .expense, transactionVehicles[entry.id] == entry.vehicleID,
        entry.odometerKilometers >= 0, entry.odometerKilometers <= vehicle.odometerKilometers
      else { throw LedgerVehicleError.invalidMaintenance(entry.id) }
    }
    for entries in Dictionary(grouping: snapshot.maintenance, by: \.vehicleID).values {
      let ordered = entries.sorted {
        let left = transactions[$0.id]?.date ?? .distantPast
        let right = transactions[$1.id]?.date ?? .distantPast
        return left == right ? $0.id.uuidString < $1.id.uuidString : left < right
      }
      var previousDate: Date?
      var previousOdometer: Int64 = 0
      var sameDateMaximum: Int64 = 0
      for entry in ordered {
        let date = transactions[entry.id]?.date ?? .distantPast
        if date != previousDate {
          previousOdometer = sameDateMaximum
          previousDate = date
        }
        guard entry.odometerKilometers >= previousOdometer else {
          throw LedgerVehicleError.invalidMaintenance(entry.id)
        }
        sameDateMaximum = max(sameDateMaximum, entry.odometerKilometers)
      }
    }
    for deadline in snapshot.deadlines {
      guard vehicles[deadline.vehicleID] != nil, !deadline.title.isEmpty,
        deadline.dueDate.timeIntervalSince1970.isFinite,
        deadline.dueDate >= .distantPast, deadline.dueDate <= .distantFuture
      else { throw LedgerVehicleError.invalidDeadline(deadline.id) }
    }
  }

  public func snapshot(for vehicleID: UUID) throws -> LedgerSnapshot {
    guard snapshot.vehicles.contains(where: { $0.id == vehicleID }) else {
      throw LedgerVehicleError.missingVehicle(vehicleID)
    }
    let tripIDs = Set(snapshot.tripVehicles.filter { $0.vehicleID == vehicleID }.map(\.tripID))
    let transactionIDs = Set(
      snapshot.transactionVehicles.filter { $0.vehicleID == vehicleID }.map(\.transactionID))
    return snapshot.replacing(
      trips: snapshot.trips.filter { tripIDs.contains($0.id) },
      transactions: snapshot.transactions.filter { transactionIDs.contains($0.id) },
      assignments: snapshot.assignments.filter { transactionIDs.contains($0.transactionID) },
      settlements: snapshot.settlements.filter { tripIDs.contains($0.id) },
      payments: snapshot.payments.filter { tripIDs.contains($0.tripID) },
      vehicles: snapshot.vehicles.filter { $0.id == vehicleID },
      tripVehicles: snapshot.tripVehicles.filter { $0.vehicleID == vehicleID },
      transactionVehicles: snapshot.transactionVehicles.filter { $0.vehicleID == vehicleID },
      maintenance: snapshot.maintenance.filter { $0.vehicleID == vehicleID },
      deadlines: snapshot.deadlines.filter { $0.vehicleID == vehicleID })
  }
}
public protocol LedgerVehicleRepository: LedgerFinanceRepository {
  func save(vehicle: LedgerVehicle) async throws
  func assignTrip(id: UUID, vehicleID: UUID?) async throws
  func saveVehicleExpense(
    transaction: LedgerTransaction, vehicleID: UUID, categoryID: UUID?,
    maintenanceOdometer: Int64?, notes: String) async throws
  func save(deadline: VehicleDeadline) async throws
  func deleteDeadline(id: UUID) async throws
}
