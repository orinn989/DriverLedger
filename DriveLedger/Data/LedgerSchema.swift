import DriveLedgerDomain
import Foundation
import SwiftData

typealias TripRecord = LedgerSchemaV1.TripRecord
typealias TransactionRecord = LedgerSchemaV1.TransactionRecord

enum LedgerPersistenceError: Error, Equatable {
  case invalidRecord(UUID)
  case duplicateInput(UUID)
}

/// First on-disk schema. Every attribute has an explicit default so the schema stays compatible
/// with the CloudKit restrictions planned for Phase 8. Identity is enforced by the repository.
enum LedgerSchemaV1: VersionedSchema {
  static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
  static var models: [any PersistentModel.Type] { [TripRecord.self, TransactionRecord.self] }

  @Model
  final class TripRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var startText: String = ""
    var destinationText: String = ""
    var startedAt: Date = Date(timeIntervalSince1970: 0)
    var endedAt: Date?
    var platformCode: String = TripPlatform.other.rawValue
    var statusCode: String = TripStatus.pending.rawValue
    var fareVND: Int64 = 0
    var commissionVND: Int64 = 0
    var additionalExpenseVND: Int64 = 0
    var tipVND: Int64 = 0
    var distanceKilometers: Double?

    init(trip: Trip) {
      id = trip.id
      apply(trip)
    }
  }

  @Model
  final class TransactionRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var title: String = ""
    var kindCode: String = TransactionKind.expense.rawValue
    var amountVND: Int64 = 0
    var date: Date = Date(timeIntervalSince1970: 0)

    init(transaction: LedgerTransaction) {
      id = transaction.id
      apply(transaction)
    }
  }
}

extension TripRecord {
  func apply(_ trip: Trip) {
    startText = trip.start
    destinationText = trip.destination
    startedAt = trip.startedAt
    endedAt = trip.endedAt
    platformCode = trip.platform.rawValue
    statusCode = trip.status.rawValue
    fareVND = trip.fare.amount
    commissionVND = trip.commission.amount
    additionalExpenseVND = trip.additionalExpense.amount
    tipVND = trip.tip.amount
    distanceKilometers = trip.distanceKilometers
  }

  func makeTrip() throws -> Trip {
    guard let platform = TripPlatform(rawValue: platformCode),
      let status = TripStatus(rawValue: statusCode),
      let fare = try? VND(fareVND), let commission = try? VND(commissionVND),
      let expense = try? VND(additionalExpenseVND), let tip = try? VND(tipVND)
    else { throw LedgerPersistenceError.invalidRecord(id) }
    return Trip(
      id: id, start: startText, destination: destinationText, startedAt: startedAt,
      endedAt: endedAt, platform: platform, status: status, fare: fare, commission: commission,
      additionalExpense: expense, tip: tip, distanceKilometers: distanceKilometers
    )
  }
}

extension TransactionRecord {
  func apply(_ transaction: LedgerTransaction) {
    title = transaction.title
    kindCode = transaction.kind.rawValue
    amountVND = transaction.amount.amount
    date = transaction.date
  }

  func makeTransaction() throws -> LedgerTransaction {
    guard let kind = TransactionKind(rawValue: kindCode), let amount = try? VND(amountVND) else {
      throw LedgerPersistenceError.invalidRecord(id)
    }
    return LedgerTransaction(id: id, title: title, kind: kind, amount: amount, date: date)
  }
}

enum LedgerMigrationPlan: SchemaMigrationPlan {
  static var schemas: [any VersionedSchema.Type] {
    [LedgerSchemaV1.self, LedgerSchemaV2.self, LedgerSchemaV3.self]
  }
  static var stages: [MigrationStage] {
    [
      .lightweight(fromVersion: LedgerSchemaV1.self, toVersion: LedgerSchemaV2.self),
      .lightweight(fromVersion: LedgerSchemaV2.self, toVersion: LedgerSchemaV3.self),
    ]
  }
}
