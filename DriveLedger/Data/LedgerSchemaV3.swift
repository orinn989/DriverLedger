import DriveLedgerDomain
import Foundation
import SwiftData

typealias VehicleRecord = LedgerSchemaV3.VehicleRecord
typealias TripVehicleRecord = LedgerSchemaV3.TripVehicleRecord
typealias TransactionVehicleRecord = LedgerSchemaV3.TransactionVehicleRecord
typealias MaintenanceRecord = LedgerSchemaV3.MaintenanceRecord
typealias DeadlineRecord = LedgerSchemaV3.DeadlineRecord

enum LedgerSchemaV3: VersionedSchema {
  static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
  static var models: [any PersistentModel.Type] {
    LedgerSchemaV2.models + [
      VehicleRecord.self, TripVehicleRecord.self,
      TransactionVehicleRecord.self, MaintenanceRecord.self, DeadlineRecord.self,
    ]
  }

  @Model final class VehicleRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var name: String = ""
    var plate: String = ""
    var odometerKilometers: Int64 = 0
    var isArchived: Bool = false

    init(vehicle: LedgerVehicle) {
      id = vehicle.id
      name = vehicle.name
      plate = vehicle.plate
      odometerKilometers = vehicle.odometerKilometers
      isArchived = vehicle.isArchived
    }

    func makeVehicle() throws -> LedgerVehicle {
      guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, odometerKilometers >= 0
      else {
        throw LedgerPersistenceError.invalidRecord(id)
      }
      return LedgerVehicle(
        id: id, name: name, plate: plate, odometerKilometers: odometerKilometers,
        isArchived: isArchived)
    }
  }

  @Model final class TripVehicleRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var vehicleID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()

    init(assignment: TripVehicleAssignment) {
      id = assignment.tripID
      vehicleID = assignment.vehicleID
    }
  }

  @Model final class TransactionVehicleRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var vehicleID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()

    init(assignment: TransactionVehicleAssignment) {
      id = assignment.transactionID
      vehicleID = assignment.vehicleID
    }
  }

  @Model final class MaintenanceRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var vehicleID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var odometerKilometers: Int64 = 0
    var notes: String = ""

    init(entry: MaintenanceEntry) {
      id = entry.id
      vehicleID = entry.vehicleID
      odometerKilometers = entry.odometerKilometers
      notes = entry.notes
    }
  }

  @Model final class DeadlineRecord {
    var id: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var vehicleID: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000000") ?? UUID()
    var title: String = ""
    var kindCode: String = VehicleDeadlineKind.other.rawValue
    var dueDate: Date = Date(timeIntervalSince1970: 0)
    var isCompleted: Bool = false

    init(deadline: VehicleDeadline) {
      id = deadline.id
      vehicleID = deadline.vehicleID
      title = deadline.title
      kindCode = deadline.kind.rawValue
      dueDate = deadline.dueDate
      isCompleted = deadline.isCompleted
    }

    func makeDeadline() throws -> VehicleDeadline {
      guard let kind = VehicleDeadlineKind(rawValue: kindCode), !title.isEmpty,
        dueDate.timeIntervalSince1970.isFinite
      else { throw LedgerPersistenceError.invalidRecord(id) }
      return VehicleDeadline(
        id: id, vehicleID: vehicleID, title: title, kind: kind,
        dueDate: dueDate, isCompleted: isCompleted)
    }
  }
}
