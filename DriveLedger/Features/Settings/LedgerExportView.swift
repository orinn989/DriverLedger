import DriveLedgerDomain
import SwiftUI
import UniformTypeIdentifiers

struct LedgerCSVDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.commaSeparatedText] }
  let content: String
  init(content: String) { self.content = content }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents,
      let text = String(data: data, encoding: .utf8)
    else {
      throw CocoaError(.fileReadCorruptFile)
    }
    content = text
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: Data(content.utf8))
  }
}

struct LedgerExportView: View {
  @Environment(LedgerViewModel.self) private var ledger
  @State private var period = ReportPeriod.thisMonth
  @State private var document: LedgerCSVDocument?
  @State private var exporting = false
  @State private var message: String?
  @State private var saved = false
  @State private var busy = false

  var body: some View {
    Form {
      if ledger.demoEnabled { Section { DemoBanner() } }
      Section("Báo cáo CSV") {
        Picker("Kỳ xuất", selection: $period) {
          ForEach(ReportPeriod.allCases) { Text($0.title).tag($0) }
        }
        Text(
          "Gồm chuyến xe, thu chi độc lập và các lần thanh toán trong kỳ. Số VND và ngày dùng định dạng Việt Nam. CSV dùng để xem báo cáo, không dùng khôi phục dữ liệu."
        )
        .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
        Button("Chọn nơi lưu CSV", systemImage: "square.and.arrow.up") {
          Task {
            busy = true
            defer { busy = false }
            do {
              guard let presentation = ledger.presentation else {
                throw LedgerInputError.storeUnavailable
              }
              let interval = try period.interval(
                containing: presentation.asOf, calendar: LedgerCalendar.vietnam)
              document = LedgerCSVDocument(
                content: try await LedgerArchiveFiles.shared.csv(
                  presentation.snapshot, interval: interval))
              exporting = true
            } catch { message = LedgerErrorMessage.text(for: error) }
          }
        }.disabled(ledger.presentation == nil || busy)
        if busy { ProgressView("Đang chuẩn bị CSV") }
      }
      Section {
        Text("File chứa dữ liệu riêng tư. Chỉ lưu hoặc chia sẻ ở nơi bạn tin cậy.").font(.footnote)
          .foregroundStyle(LedgerStyle.secondaryText)
      }
    }
    .navigationTitle("Xuất báo cáo")
    .fileExporter(
      isPresented: $exporting, document: document, contentType: .commaSeparatedText,
      defaultFilename: ledger.demoEnabled ? "DriveLedger-demo.csv" : "DriveLedger.csv"
    ) { result in
      switch result {
      case .success: saved = true
      case .failure(let error):
        if (error as NSError).code != NSUserCancelledError {
          message = "Không thể xuất file. Vui lòng chọn lại nơi lưu."
        }
      }
    }
    .alert("Đã lưu báo cáo CSV", isPresented: $saved) { Button("Đóng", role: .cancel) {} }
    .ledgerError($message)
  }
}
