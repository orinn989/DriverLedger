import DriveLedgerDomain
import Foundation
import SwiftData

@ModelActor
actor SwiftDataLedgerRepository: LedgerArchiveRepository {
  func save(trip: Trip) async throws {
    _ = try TripDraft(trip: trip).makeTrip()
    let current = try loadSnapshot()
    _ = try LedgerVehicleValidation(snapshot: current)
    let proposed = current.replacing(trips: current.trips.filter { $0.id != trip.id } + [trip])
    _ = try LedgerVehicleValidation(snapshot: proposed)
    try upsert(trips: [trip], transactions: [])
  }

  func deleteTrip(id: UUID) async throws {
    let context = makeContext()
    do {
      let descriptor = FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == id })
      for record in try context.fetch(descriptor) {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<SettlementRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<PaymentRecord>(predicate: #Predicate { $0.tripID == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<TripVehicleRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      try context.save()
    } catch {
      context.rollback()
      throw error
    }
  }

  func load() async throws -> LedgerSnapshot {
    try loadSnapshot()
  }

  private func loadSnapshot() throws -> LedgerSnapshot {
    let context = makeContext()
    let trips = try context.fetch(FetchDescriptor<TripRecord>()).map { try $0.makeTrip() }
    let transactions = try context.fetch(FetchDescriptor<TransactionRecord>()).map {
      try $0.makeTransaction()
    }
    let categories = try context.fetch(FetchDescriptor<CategoryRecord>()).map {
      try $0.makeCategory()
    }
    let assignments = try context.fetch(FetchDescriptor<AssignmentRecord>()).map {
      TransactionCategoryAssignment(transactionID: $0.id, categoryID: $0.categoryID)
    }
    let settlements = try context.fetch(FetchDescriptor<SettlementRecord>()).map {
      try $0.makeSettlement()
    }
    let payments = try context.fetch(FetchDescriptor<PaymentRecord>()).map { try $0.makePayment() }
    let vehicles = try context.fetch(FetchDescriptor<VehicleRecord>()).map { try $0.makeVehicle() }
    let tripVehicles = try context.fetch(FetchDescriptor<TripVehicleRecord>()).map {
      TripVehicleAssignment(tripID: $0.id, vehicleID: $0.vehicleID)
    }
    let transactionVehicles = try context.fetch(FetchDescriptor<TransactionVehicleRecord>()).map {
      TransactionVehicleAssignment(transactionID: $0.id, vehicleID: $0.vehicleID)
    }
    let maintenance = try context.fetch(FetchDescriptor<MaintenanceRecord>()).map {
      MaintenanceEntry(
        transactionID: $0.id, vehicleID: $0.vehicleID, odometerKilometers: $0.odometerKilometers,
        notes: $0.notes)
    }
    let deadlines = try context.fetch(FetchDescriptor<DeadlineRecord>()).map {
      try $0.makeDeadline()
    }
    let snapshot = LedgerSnapshot(
      trips: trips, transactions: transactions, categories: categories, assignments: assignments,
      settlements: settlements, payments: payments, vehicles: vehicles, tripVehicles: tripVehicles,
      transactionVehicles: transactionVehicles, maintenance: maintenance, deadlines: deadlines)
    _ = try LedgerVehicleValidation(snapshot: snapshot)
    return snapshot
  }

  func save(transaction: LedgerTransaction, categoryID: UUID?) async throws {
    _ = try TransactionDraft(transaction: transaction).makeTransaction()
    let current = try validatedSnapshot()
    var assignments = current.assignments.filter { $0.transactionID != transaction.id }
    if let categoryID {
      assignments.append(.init(transactionID: transaction.id, categoryID: categoryID))
    }
    let proposed = current.replacing(
      transactions: current.transactions.filter { $0.id != transaction.id } + [transaction],
      assignments: assignments)
    _ = try LedgerVehicleValidation(snapshot: proposed)
    let id = transaction.id
    try withSave { context in
      let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id })
      if let record = try context.fetch(descriptor).first {
        record.apply(transaction)
      } else {
        context.insert(TransactionRecord(transaction: transaction))
      }
      for record in try context.fetch(
        FetchDescriptor<AssignmentRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      if let categoryID {
        context.insert(
          AssignmentRecord(assignment: .init(transactionID: id, categoryID: categoryID)))
      }
    }
  }

  func deleteTransaction(id: UUID) async throws {
    try withSave { context in
      for record in try context.fetch(
        FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<AssignmentRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<TransactionVehicleRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<MaintenanceRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
    }
  }

  func save(category: LedgerCategory) async throws {
    let current = try validatedSnapshot()
    guard
      !current.categories.contains(where: {
        $0.id != category.id && $0.kind == category.kind
          && $0.name.compare(
            category.name, options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "vi_VN")) == .orderedSame
      })
    else { throw LedgerSettlementError.invalidCategory(category.id) }
    _ = try LedgerSettlementReporting(
      snapshot: current.replacing(
        categories: current.categories.filter { $0.id != category.id } + [category]))
    let id = category.id
    try withSave { context in
      let descriptor = FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.id == id })
      if let record = try context.fetch(descriptor).first {
        record.name = category.name
        record.kindCode = category.kind.rawValue
      } else {
        context.insert(CategoryRecord(category: category))
      }
    }
  }

  func deleteCategory(id: UUID) async throws {
    try withSave { context in
      for record in try context.fetch(
        FetchDescriptor<AssignmentRecord>(predicate: #Predicate { $0.categoryID == id }))
      {
        context.delete(record)
      }
      for record in try context.fetch(
        FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
    }
  }

  func save(settlement: TripSettlement) async throws {
    let current = try validatedSnapshot()
    _ = try LedgerSettlementReporting(
      snapshot: current.replacing(
        settlements: current.settlements.filter { $0.id != settlement.id } + [settlement]))
    let id = settlement.id
    try withSave { context in
      let descriptor = FetchDescriptor<SettlementRecord>(predicate: #Predicate { $0.id == id })
      if let record = try context.fetch(descriptor).first {
        record.modeCode = settlement.mode.rawValue
      } else {
        context.insert(SettlementRecord(settlement: settlement))
      }
    }
  }

  func save(payment: TripPayment) async throws {
    let current = try validatedSnapshot()
    _ = try LedgerSettlementReporting(
      snapshot: current.replacing(
        payments: current.payments.filter { $0.id != payment.id } + [payment]))
    let id = payment.id
    try withSave { context in
      let descriptor = FetchDescriptor<PaymentRecord>(predicate: #Predicate { $0.id == id })
      if let record = try context.fetch(descriptor).first {
        record.tripID = payment.tripID
        record.kindCode = payment.kind.rawValue
        record.amountVND = payment.amount.amount
        record.date = payment.date
      } else {
        context.insert(PaymentRecord(payment: payment))
      }
    }
  }

  func deletePayment(id: UUID) async throws {
    try withSave { context in
      for record in try context.fetch(
        FetchDescriptor<PaymentRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
    }
  }

  private func validatedSnapshot() throws -> LedgerSnapshot {
    try loadSnapshot()
  }

  func replaceSnapshot(_ snapshot: LedgerSnapshot, expected: LedgerSnapshot) async throws {
    let current = try loadSnapshot()
    guard current.canonicalized() == expected.canonicalized() else {
      throw LedgerArchiveError.staleSnapshot
    }
    try LedgerBackup.validate(snapshot)
    try withSave { context in
      try clear(TripRecord.self, in: context)
      try clear(TransactionRecord.self, in: context)
      try clear(CategoryRecord.self, in: context)
      try clear(AssignmentRecord.self, in: context)
      try clear(SettlementRecord.self, in: context)
      try clear(PaymentRecord.self, in: context)
      try clear(VehicleRecord.self, in: context)
      try clear(TripVehicleRecord.self, in: context)
      try clear(TransactionVehicleRecord.self, in: context)
      try clear(MaintenanceRecord.self, in: context)
      try clear(DeadlineRecord.self, in: context)
      for trip in snapshot.trips { context.insert(TripRecord(trip: trip)) }
      for transaction in snapshot.transactions {
        context.insert(TransactionRecord(transaction: transaction))
      }
      for category in snapshot.categories { context.insert(CategoryRecord(category: category)) }
      for assignment in snapshot.assignments {
        context.insert(AssignmentRecord(assignment: assignment))
      }
      for settlement in snapshot.settlements {
        context.insert(SettlementRecord(settlement: settlement))
      }
      for payment in snapshot.payments { context.insert(PaymentRecord(payment: payment)) }
      for vehicle in snapshot.vehicles { context.insert(VehicleRecord(vehicle: vehicle)) }
      for assignment in snapshot.tripVehicles {
        context.insert(TripVehicleRecord(assignment: assignment))
      }
      for assignment in snapshot.transactionVehicles {
        context.insert(TransactionVehicleRecord(assignment: assignment))
      }
      for entry in snapshot.maintenance { context.insert(MaintenanceRecord(entry: entry)) }
      for deadline in snapshot.deadlines { context.insert(DeadlineRecord(deadline: deadline)) }
    }
  }

  private func clear<Model: PersistentModel>(_ type: Model.Type, in context: ModelContext) throws {
    for record in try context.fetch(FetchDescriptor<Model>()) { context.delete(record) }
  }

  func save(vehicle: LedgerVehicle) async throws {
    let current = try validatedSnapshot()
    _ = try LedgerVehicleValidation(
      snapshot: current.replacing(
        vehicles: current.vehicles.filter { $0.id != vehicle.id } + [vehicle]))
    try withSave { context in try upsertVehicle(vehicle, in: context) }
  }

  func assignTrip(id: UUID, vehicleID: UUID?) async throws {
    let current = try validatedSnapshot()
    var links = current.tripVehicles.filter { $0.tripID != id }
    if let vehicleID {
      guard let vehicle = current.vehicles.first(where: { $0.id == vehicleID }), !vehicle.isArchived
      else {
        throw LedgerVehicleError.invalidVehicle(vehicleID)
      }
      links.append(.init(tripID: id, vehicleID: vehicleID))
    }
    _ = try LedgerVehicleValidation(snapshot: current.replacing(tripVehicles: links))
    try withSave { context in
      for record in try context.fetch(
        FetchDescriptor<TripVehicleRecord>(predicate: #Predicate { $0.id == id }))
      {
        context.delete(record)
      }
      if let vehicleID {
        context.insert(TripVehicleRecord(assignment: .init(tripID: id, vehicleID: vehicleID)))
      }
    }
  }

  func saveVehicleExpense(
    transaction: LedgerTransaction, vehicleID: UUID, categoryID: UUID?,
    maintenanceOdometer: Int64?, notes: String
  ) async throws {
    _ = try TransactionDraft(transaction: transaction).makeTransaction()
    let current = try validatedSnapshot()
    guard transaction.kind == .expense,
      let vehicle = current.vehicles.first(where: { $0.id == vehicleID }), !vehicle.isArchived
    else { throw LedgerVehicleError.invalidVehicle(vehicleID) }
    let updated = LedgerVehicle(
      id: vehicle.id, name: vehicle.name, plate: vehicle.plate,
      odometerKilometers: max(vehicle.odometerKilometers, maintenanceOdometer ?? 0),
      isArchived: vehicle.isArchived)
    var assignments = current.assignments.filter { $0.id != transaction.id }
    if let categoryID {
      assignments.append(.init(transactionID: transaction.id, categoryID: categoryID))
    }
    var maintenance = current.maintenance.filter { $0.id != transaction.id }
    if let maintenanceOdometer {
      maintenance.append(
        .init(
          transactionID: transaction.id, vehicleID: vehicleID,
          odometerKilometers: maintenanceOdometer, notes: notes))
    }
    let proposed = current.replacing(
      transactions: current.transactions.filter { $0.id != transaction.id } + [transaction],
      assignments: assignments,
      vehicles: current.vehicles.filter { $0.id != vehicleID } + [updated],
      transactionVehicles: current.transactionVehicles.filter { $0.id != transaction.id }
        + [.init(transactionID: transaction.id, vehicleID: vehicleID)], maintenance: maintenance)
    _ = try LedgerVehicleValidation(snapshot: proposed)
    let id = transaction.id
    try withSave { context in
      let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id })
      if let record = try context.fetch(descriptor).first {
        record.apply(transaction)
      } else {
        context.insert(TransactionRecord(transaction: transaction))
      }
      for record in try context.fetch(
        FetchDescriptor<AssignmentRecord>(predicate: #Predicate { $0.id == id }))
      { context.delete(record) }
      if let categoryID {
        context.insert(
          AssignmentRecord(assignment: .init(transactionID: id, categoryID: categoryID)))
      }
      for record in try context.fetch(
        FetchDescriptor<TransactionVehicleRecord>(predicate: #Predicate { $0.id == id }))
      { context.delete(record) }
      context.insert(
        TransactionVehicleRecord(assignment: .init(transactionID: id, vehicleID: vehicleID)))
      for record in try context.fetch(
        FetchDescriptor<MaintenanceRecord>(predicate: #Predicate { $0.id == id }))
      { context.delete(record) }
      if let entry = maintenance.first(where: { $0.id == id }) {
        context.insert(MaintenanceRecord(entry: entry))
      }
      try upsertVehicle(updated, in: context)
    }
  }

  func save(deadline: VehicleDeadline) async throws {
    let current = try validatedSnapshot()
    _ = try LedgerVehicleValidation(
      snapshot: current.replacing(
        deadlines: current.deadlines.filter { $0.id != deadline.id } + [deadline]))
    let id = deadline.id
    try withSave { context in
      if let record = try context.fetch(
        FetchDescriptor<DeadlineRecord>(predicate: #Predicate { $0.id == id })
      ).first {
        record.vehicleID = deadline.vehicleID
        record.title = deadline.title
        record.kindCode = deadline.kind.rawValue
        record.dueDate = deadline.dueDate
        record.isCompleted = deadline.isCompleted
      } else {
        context.insert(DeadlineRecord(deadline: deadline))
      }
    }
  }

  func deleteDeadline(id: UUID) async throws {
    try withSave { context in
      for record in try context.fetch(
        FetchDescriptor<DeadlineRecord>(predicate: #Predicate { $0.id == id }))
      { context.delete(record) }
    }
  }

  private func upsertVehicle(_ vehicle: LedgerVehicle, in context: ModelContext) throws {
    let id = vehicle.id
    if let record = try context.fetch(
      FetchDescriptor<VehicleRecord>(predicate: #Predicate { $0.id == id })
    ).first {
      record.name = vehicle.name
      record.plate = vehicle.plate
      record.odometerKilometers = vehicle.odometerKilometers
      record.isArchived = vehicle.isArchived
    } else {
      context.insert(VehicleRecord(vehicle: vehicle))
    }
  }

  private func withSave(_ changes: (ModelContext) throws -> Void) throws {
    let context = makeContext()
    do {
      try changes(context)
      try context.save()
    } catch {
      context.rollback()
      throw error
    }
  }

  /// Each operation owns a context, so a failed save cannot leak registered mutations into reads.
  private func makeContext() -> ModelContext {
    let context = ModelContext(modelContainer)
    context.autosaveEnabled = false
    return context
  }

  /// Inserts or updates records by stable UUID in one save. A failure rolls everything back.
  func upsert(trips: [Trip], transactions: [LedgerTransaction]) throws {
    let context = makeContext()
    var tripIDs = Set<UUID>()
    for trip in trips where !tripIDs.insert(trip.id).inserted {
      throw LedgerPersistenceError.duplicateInput(trip.id)
    }
    var transactionIDs = Set<UUID>()
    for transaction in transactions where !transactionIDs.insert(transaction.id).inserted {
      throw LedgerPersistenceError.duplicateInput(transaction.id)
    }

    do {
      for trip in trips {
        let id = trip.id
        var descriptor = FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let record = try context.fetch(descriptor).first {
          record.apply(trip)
        } else {
          context.insert(TripRecord(trip: trip))
        }
      }
      for transaction in transactions {
        let id = transaction.id
        var descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let record = try context.fetch(descriptor).first {
          record.apply(transaction)
        } else {
          context.insert(TransactionRecord(transaction: transaction))
        }
      }
      try context.save()
    } catch {
      context.rollback()
      throw error
    }
  }
}
