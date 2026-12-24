import DriveLedgerDomain
import SwiftUI
import UniformTypeIdentifiers

struct LedgerJSONDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }
  let data: Data
  init(data: Data) { self.data = data }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents, data.count <= LedgerBackup.maximumBytes
    else {
      throw LedgerArchiveError.invalidBackup
    }
    self.data = data
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

private enum BackupRestoreMode: String, CaseIterable {
  case merge, replace
  var title: String { self == .merge ? "Gộp theo mã, ưu tiên file" : "Thay thế toàn bộ sổ cục bộ" }
}

struct LedgerBackupView: View {
  @Environment(LedgerViewModel.self) private var ledger
  @State private var document: LedgerJSONDocument?
  @State private var exporting = false
  @State private var importing = false
  @State private var incoming: LedgerSnapshot?
  @State private var expected: LedgerSnapshot?
  @State private var mode = BackupRestoreMode.merge
  @State private var confirmRestore = false
  @State private var busy = false
  @State private var message: String?
  @State private var success: String?

  var body: some View {
    Form {
      Section("Bản sao JSON") {
        Text(
          "Bản sao chứa toàn bộ chuyến xe, thu chi, thanh toán, danh mục, xe và các hạn cần nhớ. Có thể khôi phục trên bản DriveLedger tương thích."
        )
        .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
        Button("Chọn nơi lưu bản sao", systemImage: "square.and.arrow.up") { exportSnapshot() }
        Button("Chọn file để khôi phục", systemImage: "square.and.arrow.down") { importing = true }
        Button("Lưu bản trước lần khôi phục gần nhất") {
          Task {
            busy = true
            defer { busy = false }
            do {
              document = LedgerJSONDocument(
                data: try await LedgerArchiveFiles.shared.latestRecovery())
              exporting = true
            } catch { message = "Chưa có bản khôi phục cục bộ hoặc không thể đọc file." }
          }
        }
      }
      if let incoming, let expected {
        Section("Kiểm tra trước khi khôi phục") {
          LabeledContent(
            "Chuyến xe hiện tại",
            value: expected.trips.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Thu chi hiện tại",
            value: expected.transactions.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Chuyến xe trong file",
            value: incoming.trips.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Khoản thu chi trong file",
            value: incoming.transactions.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Thanh toán trong file",
            value: incoming.payments.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Phương tiện trong file",
            value: incoming.vehicles.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Danh mục trong file",
            value: incoming.categories.count.formatted(.number.locale(LedgerFormat.locale)))
          LabeledContent(
            "Hạn xe trong file",
            value: incoming.deadlines.count.formatted(.number.locale(LedgerFormat.locale)))
          Picker("Cách khôi phục", selection: $mode) {
            ForEach(BackupRestoreMode.allCases, id: \.self) { Text($0.title).tag($0) }
          }
          Text(
            mode == .merge
              ? "Bản ghi cùng mã sẽ lấy nội dung từ file; bản ghi ngoài file được giữ lại. Gộp không hợp lệ sẽ bị từ chối."
              : "Toàn bộ sổ hiện tại sẽ được thay bằng dữ liệu trong file. Bản trước khi thay được giữ cục bộ để khôi phục lại."
          )
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
          Button("Khôi phục dữ liệu", role: .destructive) { confirmRestore = true }
          Button("Bỏ file đã chọn", role: .cancel) {
            self.incoming = nil
            self.expected = nil
          }
        }
      }
      Section {
        Text(
          "File chứa dữ liệu riêng tư và không được mã hóa bởi chức năng xuất này. Chọn nơi lưu bạn tin cậy."
        )
        .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
      }
      if busy { ProgressView("Đang xử lý dữ liệu") }
    }
    .disabled(busy || ledger.demoEnabled)
    .navigationTitle("Sao lưu và khôi phục")
    .fileImporter(
      isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false
    ) { result in
      switch result {
      case .success(let urls): if let url = urls.first { importFile(url) }
      case .failure: message = "Không thể mở file đã chọn."
      }
    }
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .json,
      defaultFilename: "DriveLedger-backup.json"
    ) { result in
      switch result {
      case .success: success = "Đã lưu bản sao JSON."
      case .failure(let error):
        if (error as NSError).code != NSUserCancelledError {
          message = "Không thể lưu bản sao. Vui lòng chọn lại nơi lưu."
        }
      }
    }
    .confirmationDialog(
      "Khôi phục sổ thu chi từ file này?", isPresented: $confirmRestore, titleVisibility: .visible
    ) {
      Button(mode == .replace ? "Thay thế sổ hiện tại" : "Gộp dữ liệu từ file", role: .destructive)
      { restore() }
      Button("Hủy", role: .cancel) {}
    } message: {
      Text(
        "Một bản sao của sổ hiện tại sẽ được giữ cục bộ trước khi ghi. Nếu dữ liệu đã đổi trong lúc xem file, bạn cần chọn lại file."
      )
    }
    .alert(
      "Hoàn tất", isPresented: Binding(get: { success != nil }, set: { if !$0 { success = nil } })
    ) {
      Button("Đóng", role: .cancel) {}
    } message: {
      Text(success ?? "")
    }
    .ledgerError($message)
  }

  private func exportSnapshot() {
    Task {
      busy = true
      defer { busy = false }
      do {
        let snapshot = try await ledger.liveSnapshotForArchive()
        document = LedgerJSONDocument(data: try await LedgerArchiveFiles.shared.encoded(snapshot))
        exporting = true
      } catch { message = LedgerErrorMessage.text(for: error) }
    }
  }

  private func importFile(_ url: URL) {
    Task {
      busy = true
      defer { busy = false }
      do {
        let data = try await LedgerArchiveFiles.shared.read(url)
        let snapshot = try await LedgerArchiveFiles.shared.decoded(data)
        expected = try await ledger.liveSnapshotForArchive()
        incoming = snapshot
      } catch { message = LedgerErrorMessage.text(for: error) }
    }
  }

  private func restore() {
    guard let incoming, let expected else { return }
    Task {
      busy = true
      defer { busy = false }
      do {
        let replacement =
          mode == .replace
          ? incoming : try LedgerBackup.merging(current: expected, incoming: incoming)
        try await LedgerArchiveFiles.shared.preserveRecovery(expected)
        try await ledger.restore(replacement, expected: expected)
        self.incoming = nil
        self.expected = nil
        success = "Đã khôi phục dữ liệu. Bản trước khi thay được giữ cục bộ."
      } catch { message = LedgerErrorMessage.text(for: error) }
    }
  }
}
