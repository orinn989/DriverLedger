import Foundation

public enum TripPlatform: String, CaseIterable, Sendable, Codable {
  case independent, grab, be, xanhSM, other
}
public enum TripStatus: String, CaseIterable, Sendable, Codable {
  case pending, inProgress, completed, cancelled
}
public struct Trip: Identifiable, Equatable, Sendable {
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
public enum TransactionKind: String, Sendable, Codable {
  case income, expense
}
public struct LedgerTransaction: Identifiable, Equatable, Sendable {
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
public struct LedgerSnapshot: Equatable, Sendable {
  public let trips: [Trip]
  public let transactions: [LedgerTransaction]

  public init(trips: [Trip], transactions: [LedgerTransaction]) {
    self.trips = trips
    self.transactions = transactions
  }

  public static let empty = Self(trips: [], transactions: [])

  public var isEmpty: Bool { trips.isEmpty && transactions.isEmpty }
}
public protocol LedgerRepository: Sendable {
  func load() async throws -> LedgerSnapshot
}
public protocol LedgerWritingRepository: LedgerRepository {
  func save(trip: Trip) async throws
  func deleteTrip(id: UUID) async throws
}
