import DriveLedgerDomain
import Foundation

actor LedgerArchiveFiles {
  static let shared = LedgerArchiveFiles()

  func encoded(_ snapshot: LedgerSnapshot) throws -> Data { try LedgerBackup.encode(snapshot) }
  func csv(_ snapshot: LedgerSnapshot, interval: DateInterval) throws -> String {
    try LedgerCSV.export(snapshot: snapshot, in: interval)
  }

  func read(_ url: URL) throws -> Data {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    var data = Data()
    while let chunk = try handle.read(upToCount: 1_024 * 1_024), !chunk.isEmpty {
      guard data.count <= LedgerBackup.maximumBytes - chunk.count else {
        throw LedgerArchiveError.tooLarge
      }
      data.append(chunk)
    }
    return data
  }

  func decoded(_ data: Data) throws -> LedgerSnapshot { try LedgerBackup.decode(data) }

  func preserveRecovery(_ snapshot: LedgerSnapshot) throws {
    let data = try LedgerBackup.encode(snapshot)
    let url = try recoveryURL()
    try data.write(to: url, options: [.atomic, .completeFileProtection])
  }

  func latestRecovery() throws -> Data {
    try read(recoveryURL())
  }

  private func recoveryURL() throws -> URL {
    let directory = try FileManager.default.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("LedgerRecovery", isDirectory: true)
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    return directory.appendingPathComponent("latest-before-restore.json")
  }
}
