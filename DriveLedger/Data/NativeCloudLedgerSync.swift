@preconcurrency import CloudKit
import DriveLedgerDomain
import Foundation

/// Explicit, private-database synchronization. The default build never creates this adapter.
actor NativeCloudLedgerSync: LedgerCloudSynchronizing {
  private let repository: any LedgerArchiveRepository
  private let container: CKContainer
  private let containerIdentifier: String
  private let recordID = CKRecord.ID(recordName: "ledger-v1")
  private var pending: Plan?
  private struct Plan {
    let id: UUID
    let createdAt: Date
    let record: CKRecord
    let account: String
    let base: LedgerSnapshot
    let local: LedgerSnapshot
    let remote: LedgerSnapshot
  }

  init(repository: any LedgerArchiveRepository, containerIdentifier: String) {
    self.repository = repository
    self.containerIdentifier = containerIdentifier
    container = CKContainer(identifier: containerIdentifier)
  }

  func prepare() async throws -> LedgerSyncPreview {
    pending = nil
    do {
      guard try await container.accountStatus() == .available else {
        throw LedgerSyncError.accountUnavailable
      }
      let account = try await container.userRecordID().recordName
      let record: CKRecord
      do { record = try await container.privateCloudDatabase.record(for: recordID) } catch let error
        as CKError where error.code == .unknownItem
      {
        record = CKRecord(recordType: "DriveLedgerLedger", recordID: recordID)
      }
      let remote: LedgerSnapshot
      if let asset = record["snapshot"] as? CKAsset, let url = asset.fileURL {
        remote = try LedgerBackup.decode(await LedgerArchiveFiles.shared.read(url))
      } else if record.recordChangeTag == nil {
        remote = .empty
      } else {
        throw LedgerArchiveError.invalidBackup
      }
      let baseURL = try stateDirectory(account: account).appendingPathComponent("base.json")
      let base: LedgerSnapshot
      if FileManager.default.fileExists(atPath: baseURL.path) {
        base = try LedgerBackup.decode(await LedgerArchiveFiles.shared.read(baseURL))
      } else {
        base = .empty
      }
      let local = try await repository.load()
      let result = try LedgerReconciler.reconcile(base: base, local: local, remote: remote)
      let id = UUID()
      pending = Plan(
        id: id, createdAt: Date(), record: record, account: account, base: base, local: local,
        remote: remote)
      return LedgerSyncPreview(id: id, local: local, remote: remote, reconciliation: result)
    } catch { throw mapped(error) }
  }

  func apply(previewID: UUID, resolution: LedgerSyncResolution) async throws -> Date {
    guard let plan = pending, plan.id == previewID, Date().timeIntervalSince(plan.createdAt) < 600
    else {
      throw LedgerSyncError.previewExpired
    }
    // Consume the preview before suspension so two confirmation taps cannot upload twice.
    pending = nil
    do {
      let candidate: LedgerSnapshot
      switch resolution {
      case .keepLocalLedger: candidate = plan.local
      case .keepRemoteLedger: candidate = plan.remote
      default:
        let policy: LedgerMergePolicy =
          resolution == .preferLocalChanges
          ? .preferLocal
          : resolution == .preferRemoteChanges ? .preferRemote : .requireReview
        let result = try LedgerReconciler.reconcile(
          base: plan.base, local: plan.local, remote: plan.remote, policy: policy)
        guard let snapshot = result.snapshot else { throw LedgerArchiveError.unresolvedConflicts }
        candidate = snapshot
      }
      guard try await repository.load().canonicalized() == plan.local.canonicalized() else {
        throw LedgerArchiveError.staleSnapshot
      }
      guard try await container.userRecordID().recordName == plan.account else {
        throw LedgerSyncError.accountUnavailable
      }
      try await LedgerArchiveFiles.shared.preserveRecovery(plan.local)
      let directory = try stateDirectory(account: plan.account)
      let temporary = directory.appendingPathComponent("upload-\(UUID().uuidString).json")
      defer { try? FileManager.default.removeItem(at: temporary) }
      let data = try LedgerBackup.encode(candidate)
      try data.write(to: temporary, options: [.atomic, .completeFileProtection])
      plan.record["snapshot"] = CKAsset(fileURL: temporary)
      let result = try await container.privateCloudDatabase.modifyRecords(
        saving: [plan.record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: false
      )
      guard let saved = result.saveResults[recordID] else { throw LedgerSyncError.unavailable }
      _ = try saved.get()
      try await repository.replaceSnapshot(candidate, expected: plan.local)
      // The base advances only after both stores accept the same graph.
      try data.write(
        to: directory.appendingPathComponent("base.json"),
        options: [.atomic, .completeFileProtection])
      let completed = Date()
      try JSONEncoder().encode(completed).write(
        to: directory.appendingPathComponent("last-sync.json"),
        options: [.atomic, .completeFileProtection])
      return completed
    } catch { throw mapped(error) }
  }

  func lastSuccessfulSync() async -> Date? {
    guard let account = try? await container.userRecordID().recordName,
      let url = try? stateDirectory(account: account).appendingPathComponent("last-sync.json"),
      let data = try? await LedgerArchiveFiles.shared.read(url)
    else { return nil }
    return try? JSONDecoder().decode(Date.self, from: data)
  }

  private func stateDirectory(account: String) throws -> URL {
    // Keep merge ancestry separate for each Apple account and container configuration.
    let namespace = Data("\(containerIdentifier)/\(account)".utf8).base64EncodedString()
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "+", with: "-")
    let url = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true
    ).appendingPathComponent("LedgerCloudSync", isDirectory: true).appendingPathComponent(
      namespace, isDirectory: true)
    try FileManager.default.createDirectory(
      at: url, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    return url
  }

  private func mapped(_ error: any Error) -> any Error {
    guard let error = error as? CKError else { return error }
    switch error.code {
    case .notAuthenticated: return LedgerSyncError.accountUnavailable
    case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited:
      return LedgerSyncError.networkUnavailable
    case .serverRecordChanged: return LedgerSyncError.serverChanged
    case .quotaExceeded: return LedgerSyncError.quotaExceeded
    default: return LedgerSyncError.unavailable
    }
  }
}
