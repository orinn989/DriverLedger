import DriveLedgerDomain
import Foundation
import SwiftData

@ModelActor
actor SwiftDataLedgerRepository: LedgerWritingRepository {
  func save(trip: Trip) async throws {
    _ = try TripDraft(trip: trip).makeTrip()
    let current = try await load()
    let proposed = LedgerSnapshot(
      trips: current.trips.filter { $0.id != trip.id } + [trip],
      transactions: current.transactions)
    _ = try LedgerReporting(snapshot: proposed).allTimeSummary()
    try upsert(trips: [trip], transactions: [])
  }

  func deleteTrip(id: UUID) async throws {
    do {
      let descriptor = FetchDescriptor<TripRecord>(predicate: #Predicate { $0.id == id })
      for record in try modelContext.fetch(descriptor) {
        modelContext.delete(record)
      }
      try modelContext.save()
    } catch {
      modelContext.rollback()
      throw error
    }
  }

  func load() async throws -> LedgerSnapshot {
    let trips = try modelContext.fetch(FetchDescriptor<TripRecord>()).map { try $0.makeTrip() }
    let transactions = try modelContext.fetch(FetchDescriptor<TransactionRecord>()).map {
      try $0.makeTransaction()
    }
    return LedgerSnapshot(trips: trips, transactions: transactions)
  }

  /// Inserts or updates records by stable UUID in one save. A failure rolls everything back.
  func upsert(trips: [Trip], transactions: [LedgerTransaction]) throws {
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
        if let record = try modelContext.fetch(descriptor).first {
          record.apply(trip)
        } else {
          modelContext.insert(TripRecord(trip: trip))
        }
      }
      for transaction in transactions {
        let id = transaction.id
        var descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let record = try modelContext.fetch(descriptor).first {
          record.apply(transaction)
        } else {
          modelContext.insert(TransactionRecord(transaction: transaction))
        }
      }
      try modelContext.save()
    } catch {
      modelContext.rollback()
      throw error
    }
  }
}
