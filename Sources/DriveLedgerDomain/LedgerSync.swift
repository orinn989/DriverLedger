import Foundation

public enum LedgerSyncResolution: String, Sendable {
  case merge, preferLocalChanges, preferRemoteChanges, keepLocalLedger, keepRemoteLedger
}

public struct LedgerSyncPreview: Identifiable, Sendable {
  public let id: UUID
  public let local: LedgerSnapshot
  public let remote: LedgerSnapshot
  public let localTrips: Int
  public let remoteTrips: Int
  public let localTransactions: Int
  public let remoteTransactions: Int
  public let conflicts: [LedgerMergeConflict]
  public let requiresWholeLedgerChoice: Bool

  public init(
    id: UUID, local: LedgerSnapshot, remote: LedgerSnapshot, reconciliation: LedgerReconciliation
  ) {
    self.id = id
    self.local = local
    self.remote = remote
    localTrips = local.trips.count
    remoteTrips = remote.trips.count
    localTransactions = local.transactions.count
    remoteTransactions = remote.transactions.count
    conflicts = reconciliation.conflicts
    requiresWholeLedgerChoice = reconciliation.requiresWholeLedgerChoice
  }
}

public enum LedgerSyncError: Error, Sendable {
  case accountUnavailable, networkUnavailable, serverChanged, previewExpired, quotaExceeded,
    unavailable
}

public protocol LedgerCloudSynchronizing: Sendable {
  func prepare() async throws -> LedgerSyncPreview
  func apply(previewID: UUID, resolution: LedgerSyncResolution) async throws -> Date
  func lastSuccessfulSync() async -> Date?
}
