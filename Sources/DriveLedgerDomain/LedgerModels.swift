import Foundation

public enum TripPlatform: String, CaseIterable, Sendable, Codable {
  case independent, grab, be, xanhSM, other
}
public enum TripStatus: String, CaseIterable, Sendable, Codable {
  case pending, inProgress, completed, cancelled
}
public struct Trip: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let start: String
  public let destination: String
  public let startedAt: Date
  public let endedAt: Date?
  public let platform: TripPlatform
  public let status: TripStatus
  public let fare: VND
  public let commission: VND
  public let additionalExpense: VND
  public let tip: VND
  public let distanceKilometers: Double?

  public init(
    id: UUID, start: String, destination: String, startedAt: Date, endedAt: Date?,
    platform: TripPlatform, status: TripStatus, fare: VND, commission: VND,
    additionalExpense: VND, tip: VND, distanceKilometers: Double?
  ) {
    self.id = id
    self.start = start
    self.destination = destination
    self.startedAt = startedAt
    self.endedAt = endedAt
    self.platform = platform
    self.status = status
    self.fare = fare
    self.commission = commission
    self.additionalExpense = additionalExpense
    self.tip = tip
    self.distanceKilometers = distanceKilometers
  }

  public var accountingDate: Date { endedAt ?? startedAt }
}
public enum TransactionKind: String, CaseIterable, Sendable, Codable {
  case income, expense
}
public struct LedgerTransaction: Identifiable, Equatable, Sendable, Codable {
  public let id: UUID
  public let title: String
  public let kind: TransactionKind
  public let amount: VND
  public let date: Date

  public init(id: UUID, title: String, kind: TransactionKind, amount: VND, date: Date) {
    self.id = id
    self.title = title
    self.kind = kind
    self.amount = amount
    self.date = date
  }
}
public struct LedgerSnapshot: Equatable, Sendable, Codable {
  public let trips: [Trip]
  public let transactions: [LedgerTransaction]
  public let categories: [LedgerCategory]
  public let assignments: [TransactionCategoryAssignment]
  public let settlements: [TripSettlement]
  public let payments: [TripPayment]
  public let vehicles: [LedgerVehicle]
  public let tripVehicles: [TripVehicleAssignment]
  public let transactionVehicles: [TransactionVehicleAssignment]
  public let maintenance: [MaintenanceEntry]
  public let deadlines: [VehicleDeadline]

  public init(
    trips: [Trip], transactions: [LedgerTransaction], categories: [LedgerCategory] = [],
    assignments: [TransactionCategoryAssignment] = [], settlements: [TripSettlement] = [],
    payments: [TripPayment] = [], vehicles: [LedgerVehicle] = [],
    tripVehicles: [TripVehicleAssignment] = [],
    transactionVehicles: [TransactionVehicleAssignment] = [],
    maintenance: [MaintenanceEntry] = [], deadlines: [VehicleDeadline] = []
  ) {
    self.trips = trips
    self.transactions = transactions
    self.categories = categories
    self.assignments = assignments
    self.settlements = settlements
    self.payments = payments
    self.vehicles = vehicles
    self.tripVehicles = tripVehicles
    self.transactionVehicles = transactionVehicles
    self.maintenance = maintenance
    self.deadlines = deadlines
  }

  public static let empty = Self(trips: [], transactions: [])

  private enum CodingKeys: String, CodingKey {
    case trips, transactions, categories, assignments, settlements, payments, vehicles
    case tripVehicles, transactionVehicles, maintenance, deadlines
  }

  public init(from decoder: any Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      trips: try values.decode([Trip].self, forKey: .trips),
      transactions: try values.decode([LedgerTransaction].self, forKey: .transactions),
      categories: try values.decodeIfPresent([LedgerCategory].self, forKey: .categories) ?? [],
      assignments: try values.decodeIfPresent(
        [TransactionCategoryAssignment].self, forKey: .assignments) ?? [],
      settlements: try values.decodeIfPresent([TripSettlement].self, forKey: .settlements) ?? [],
      payments: try values.decodeIfPresent([TripPayment].self, forKey: .payments) ?? [],
      vehicles: try values.decodeIfPresent([LedgerVehicle].self, forKey: .vehicles) ?? [],
      tripVehicles: try values.decodeIfPresent([TripVehicleAssignment].self, forKey: .tripVehicles)
        ?? [],
      transactionVehicles: try values.decodeIfPresent(
        [TransactionVehicleAssignment].self, forKey: .transactionVehicles) ?? [],
      maintenance: try values.decodeIfPresent([MaintenanceEntry].self, forKey: .maintenance) ?? [],
      deadlines: try values.decodeIfPresent([VehicleDeadline].self, forKey: .deadlines) ?? [])
  }

  public var isEmpty: Bool { trips.isEmpty && transactions.isEmpty }

  public func replacing(
    trips: [Trip]? = nil, transactions: [LedgerTransaction]? = nil,
    categories: [LedgerCategory]? = nil, assignments: [TransactionCategoryAssignment]? = nil,
    settlements: [TripSettlement]? = nil, payments: [TripPayment]? = nil,
    vehicles: [LedgerVehicle]? = nil, tripVehicles: [TripVehicleAssignment]? = nil,
    transactionVehicles: [TransactionVehicleAssignment]? = nil,
    maintenance: [MaintenanceEntry]? = nil,
    deadlines: [VehicleDeadline]? = nil
  ) -> Self {
    Self(
      trips: trips ?? self.trips, transactions: transactions ?? self.transactions,
      categories: categories ?? self.categories, assignments: assignments ?? self.assignments,
      settlements: settlements ?? self.settlements, payments: payments ?? self.payments,
      vehicles: vehicles ?? self.vehicles, tripVehicles: tripVehicles ?? self.tripVehicles,
      transactionVehicles: transactionVehicles ?? self.transactionVehicles,
      maintenance: maintenance ?? self.maintenance, deadlines: deadlines ?? self.deadlines)
  }
}
public protocol LedgerRepository: Sendable {
  func load() async throws -> LedgerSnapshot
}
public protocol LedgerWritingRepository: LedgerRepository {
  func save(trip: Trip) async throws
  func deleteTrip(id: UUID) async throws
}
public protocol LedgerFinanceRepository: LedgerWritingRepository {
  func save(transaction: LedgerTransaction, categoryID: UUID?) async throws
  func deleteTransaction(id: UUID) async throws
  func save(category: LedgerCategory) async throws
  func deleteCategory(id: UUID) async throws
  func save(settlement: TripSettlement) async throws
  func save(payment: TripPayment) async throws
  func deletePayment(id: UUID) async throws
}
