import DriveLedgerDomain
import Foundation
import SwiftData

typealias CategoryRecord = LedgerSchemaV2.CategoryRecord
typealias AssignmentRecord = LedgerSchemaV2.AssignmentRecord
typealias SettlementRecord = LedgerSchemaV2.SettlementRecord
typealias PaymentRecord = LedgerSchemaV2.PaymentRecord

/// Adds settlement and classification tables while retaining the frozen v1 ledger entities.
enum LedgerSchemaV2: VersionedSchema {
  static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
  static var models: [any PersistentModel.Type] {
    [
      TripRecord.self, TransactionRecord.self, CategoryRecord.self,
      AssignmentRecord.self, SettlementRecord.self, PaymentRecord.self,
    ]
  }

  @Model final class CategoryRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var name: String = ""
    var kindCode: String = TransactionKind.expense.rawValue

    init(category: LedgerCategory) {
      id = category.id
      name = category.name
      kindCode = category.kind.rawValue
    }

    func makeCategory() throws -> LedgerCategory {
      guard let kind = TransactionKind(rawValue: kindCode),
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else { throw LedgerPersistenceError.invalidRecord(id) }
      return LedgerCategory(id: id, name: name, kind: kind)
    }
  }

  @Model final class AssignmentRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var categoryID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()

    init(assignment: TransactionCategoryAssignment) {
      id = assignment.transactionID
      categoryID = assignment.categoryID
    }
  }

  @Model final class SettlementRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var modeCode: String = CommissionSettlementMode.separate.rawValue

    init(settlement: TripSettlement) {
      id = settlement.id
      modeCode = settlement.mode.rawValue
    }

    func makeSettlement() throws -> TripSettlement {
      guard let mode = CommissionSettlementMode(rawValue: modeCode) else {
        throw LedgerPersistenceError.invalidRecord(id)
      }
      return TripSettlement(tripID: id, mode: mode)
    }
  }

  @Model final class PaymentRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var tripID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var kindCode: String = TripPaymentKind.payout.rawValue
    var amountVND: Int64 = 0
    var date: Date = Date(timeIntervalSince1970: 0)

    init(payment: TripPayment) {
      id = payment.id
      tripID = payment.tripID
      kindCode = payment.kind.rawValue
      amountVND = payment.amount.amount
      date = payment.date
    }

    func makePayment() throws -> TripPayment {
      guard let kind = TripPaymentKind(rawValue: kindCode), let amount = try? VND(amountVND) else {
        throw LedgerPersistenceError.invalidRecord(id)
      }
      return TripPayment(id: id, tripID: tripID, kind: kind, amount: amount, date: date)
    }
  }
}
