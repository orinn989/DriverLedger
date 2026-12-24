import DriveLedgerDomain
import Foundation
import SwiftData

@ModelActor
actor SwiftDataLedgerRepository: LedgerFinanceRepository {
  func save(trip: Trip) async throws {
    _ = try TripDraft(trip: trip).makeTrip()
    let current = try loadSnapshot()
    _ = try LedgerSettlementReporting(snapshot: current)
    let proposed = current.replacing(trips: current.trips.filter { $0.id != trip.id } + [trip])
    _ = try LedgerSettlementReporting(snapshot: proposed)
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
    return LedgerSnapshot(
      trips: trips, transactions: transactions, categories: categories, assignments: assignments,
      settlements: settlements, payments: payments)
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
    _ = try LedgerSettlementReporting(snapshot: proposed)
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
    let snapshot = try loadSnapshot()
    _ = try LedgerSettlementReporting(snapshot: snapshot)
    return snapshot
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
