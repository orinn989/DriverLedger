import Foundation

public enum LedgerArchiveError: Error, Equatable, Sendable {
  case tooLarge, unsupportedVersion, invalidBackup, unresolvedConflicts, staleSnapshot,
    cloudNotConfigured
}

public enum LedgerBackup {
  public static let maximumBytes = 50 * 1_024 * 1_024
  public static let formatVersion = 1
  public static let schemaVersion = 3

  private struct Header: Decodable {
    let formatVersion: Int
    let schemaVersion: Int?
  }
  private struct Envelope: Codable {
    let formatVersion: Int
    let schemaVersion: Int?
    let createdAt: Date
    let snapshot: LedgerSnapshot
  }

  public static func encode(_ snapshot: LedgerSnapshot, createdAt: Date = Date()) throws -> Data {
    try validate(snapshot)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    let data = try encoder.encode(
      Envelope(
        formatVersion: formatVersion, schemaVersion: schemaVersion, createdAt: createdAt,
        snapshot: snapshot.canonicalized()))
    guard data.count <= maximumBytes else { throw LedgerArchiveError.tooLarge }
    return data
  }

  public static func decode(_ data: Data) throws -> LedgerSnapshot {
    guard data.count <= maximumBytes else { throw LedgerArchiveError.tooLarge }
    do {
      let decoder = JSONDecoder()
      let header = try decoder.decode(Header.self, from: data)
      guard header.formatVersion == formatVersion else {
        throw LedgerArchiveError.unsupportedVersion
      }
      guard (1...schemaVersion).contains(header.schemaVersion ?? 1) else {
        throw LedgerArchiveError.unsupportedVersion
      }
      let envelope = try decoder.decode(Envelope.self, from: data)
      try validate(envelope.snapshot)
      return envelope.snapshot.canonicalized()
    } catch let error as LedgerArchiveError { throw error } catch {
      throw LedgerArchiveError.invalidBackup
    }
  }

  public static func validate(_ snapshot: LedgerSnapshot) throws {
    for trip in snapshot.trips {
      guard !trip.start.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !trip.destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        validDate(trip.startedAt), validDate(trip.accountingDate),
        trip.endedAt.map(validDate) ?? true,
        trip.endedAt.map({ $0 >= trip.startedAt }) ?? true,
        trip.distanceKilometers.map({ $0.isFinite && $0 >= 0 }) ?? true
      else { throw LedgerArchiveError.invalidBackup }
    }
    for transaction in snapshot.transactions {
      guard !transaction.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        validDate(transaction.date)
      else {
        throw LedgerArchiveError.invalidBackup
      }
    }
    for category in snapshot.categories {
      let name = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty, name == category.name else {
        throw LedgerSettlementError.invalidCategory(category.id)
      }
    }
    for vehicle in snapshot.vehicles {
      let name = vehicle.name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty, name == vehicle.name,
        vehicle.plate == vehicle.plate.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
      else { throw LedgerVehicleError.invalidVehicle(vehicle.id) }
    }
    for deadline in snapshot.deadlines {
      let title = deadline.title.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !title.isEmpty, title == deadline.title, validDate(deadline.dueDate) else {
        throw LedgerVehicleError.invalidDeadline(deadline.id)
      }
    }
    _ = try LedgerVehicleValidation(snapshot: snapshot)
  }

  private static func validDate(_ date: Date) -> Bool {
    date.timeIntervalSince1970.isFinite && date >= .distantPast && date <= .distantFuture
  }

  public static func merging(current: LedgerSnapshot, incoming: LedgerSnapshot) throws
    -> LedgerSnapshot
  {
    let result = try LedgerReconciler.reconcile(
      base: .empty, local: current, remote: incoming, policy: .preferRemote)
    guard let snapshot = result.snapshot else { throw LedgerArchiveError.unresolvedConflicts }
    return snapshot
  }
}

extension LedgerSnapshot {
  public func canonicalized() -> Self {
    replacing(
      trips: ordered(trips), transactions: ordered(transactions), categories: ordered(categories),
      assignments: ordered(assignments), settlements: ordered(settlements),
      payments: ordered(payments),
      vehicles: ordered(vehicles), tripVehicles: ordered(tripVehicles),
      transactionVehicles: ordered(transactionVehicles),
      maintenance: ordered(maintenance), deadlines: ordered(deadlines))
  }

  private func ordered<T: Identifiable>(_ records: [T]) -> [T] where T.ID == UUID {
    records.sorted { $0.id.uuidString < $1.id.uuidString }
  }
}

public enum LedgerMergePolicy: String, CaseIterable, Sendable {
  case requireReview, preferLocal, preferRemote
}

public enum LedgerEntityKind: String, CaseIterable, Sendable {
  case trips, transactions, categories, assignments, settlements, payments, vehicles
  case tripVehicles, transactionVehicles, maintenance, deadlines
}

public struct LedgerMergeConflict: Identifiable, Equatable, Sendable {
  public let entity: LedgerEntityKind
  public let recordID: UUID
  public let localDeleted: Bool
  public let remoteDeleted: Bool
  public var id: String { "\(entity.rawValue)/\(recordID.uuidString)" }
}

public struct LedgerReconciliation: Sendable {
  public let snapshot: LedgerSnapshot?
  public let conflicts: [LedgerMergeConflict]
  public let requiresWholeLedgerChoice: Bool
}

public enum LedgerReconciler {
  /// Three-way record reconciliation. No timestamp guesses or silent wins for concurrent edits.
  public static func reconcile(
    base: LedgerSnapshot, local: LedgerSnapshot, remote: LedgerSnapshot,
    policy: LedgerMergePolicy = .requireReview
  ) throws -> LedgerReconciliation {
    try LedgerBackup.validate(base)
    try LedgerBackup.validate(local)
    try LedgerBackup.validate(remote)
    var conflicts: [LedgerMergeConflict] = []
    func merge<T: Identifiable & Equatable>(
      _ old: [T], _ left: [T], _ right: [T], _ entity: LedgerEntityKind
    ) -> [T] where T.ID == UUID {
      let old = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
      let left = Dictionary(uniqueKeysWithValues: left.map { ($0.id, $0) })
      let right = Dictionary(uniqueKeysWithValues: right.map { ($0.id, $0) })
      let ids = Set(old.keys).union(left.keys).union(right.keys).sorted {
        $0.uuidString < $1.uuidString
      }
      var result: [T] = []
      for id in ids {
        let b = old[id]
        let l = left[id]
        let r = right[id]
        let chosen: T?
        if l == r {
          chosen = l
        } else if l == b {
          chosen = r
        } else if r == b {
          chosen = l
        } else {
          conflicts.append(
            .init(entity: entity, recordID: id, localDeleted: l == nil, remoteDeleted: r == nil))
          chosen = policy == .preferRemote ? r : l
        }
        if let chosen { result.append(chosen) }
      }
      return result
    }
    let proposed = LedgerSnapshot(
      trips: merge(base.trips, local.trips, remote.trips, .trips),
      transactions: merge(
        base.transactions, local.transactions, remote.transactions, .transactions),
      categories: merge(base.categories, local.categories, remote.categories, .categories),
      assignments: merge(base.assignments, local.assignments, remote.assignments, .assignments),
      settlements: merge(base.settlements, local.settlements, remote.settlements, .settlements),
      payments: merge(base.payments, local.payments, remote.payments, .payments),
      vehicles: merge(base.vehicles, local.vehicles, remote.vehicles, .vehicles),
      tripVehicles: merge(
        base.tripVehicles, local.tripVehicles, remote.tripVehicles, .tripVehicles),
      transactionVehicles: merge(
        base.transactionVehicles, local.transactionVehicles, remote.transactionVehicles,
        .transactionVehicles),
      maintenance: merge(base.maintenance, local.maintenance, remote.maintenance, .maintenance),
      deadlines: merge(base.deadlines, local.deadlines, remote.deadlines, .deadlines))
    if policy == .requireReview && !conflicts.isEmpty {
      return LedgerReconciliation(
        snapshot: nil, conflicts: conflicts, requiresWholeLedgerChoice: false)
    }
    do {
      try LedgerBackup.validate(proposed)
      return LedgerReconciliation(
        snapshot: proposed.canonicalized(), conflicts: conflicts, requiresWholeLedgerChoice: false)
    } catch {
      // Cross-record dependencies may conflict even when no individual UUID had two edits.
      return LedgerReconciliation(
        snapshot: nil, conflicts: conflicts, requiresWholeLedgerChoice: true)
    }
  }
}

public protocol LedgerArchiveRepository: LedgerVehicleRepository {
  func replaceSnapshot(_ snapshot: LedgerSnapshot, expected: LedgerSnapshot) async throws
}
