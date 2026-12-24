import DriveLedgerDomain
import SwiftUI

struct CloudSyncSettingsView: View {
  @Environment(LedgerViewModel.self) private var ledger
  @State private var preview: LedgerSyncPreview?
  @State private var resolution = LedgerSyncResolution.merge
  @State private var lastSync: Date?
  @State private var busy = false
  @State private var confirmation = false
  @State private var message: String?

  var body: some View {
    Form {
      Section {
        Text(
          "Sổ luôn được lưu trên máy. Đồng bộ chỉ chạy khi bạn yêu cầu; lỗi mạng không xóa dữ liệu cục bộ."
        )
        if !ledger.cloudConfigured {
          Text(
            "Đồng bộ iCloud chưa được bật trong bản ứng dụng này. Bạn vẫn có thể sao lưu bằng file."
          )
          .foregroundStyle(.secondary)
        } else {
          if let lastSync {
            LabeledContent(
              "Lần hoàn tất gần nhất",
              value: LedgerFormat.date(
                lastSync, style: .dateTime.day().month().year().hour().minute()))
          }
          Button("Kiểm tra dữ liệu iCloud", systemImage: "icloud.and.arrow.down") {
            Task {
              busy = true
              defer { busy = false }
              do {
                preview = try await ledger.prepareCloudSync()
                resolution = .merge
              } catch { message = LedgerErrorMessage.text(for: error) }
            }
          }
        }
      }
      if let preview {
        Section("Kiểm tra trước khi đồng bộ") {
          LabeledContent("Chuyến xe trên máy", value: "\(preview.localTrips)")
          LabeledContent("Chuyến xe trên iCloud", value: "\(preview.remoteTrips)")
          LabeledContent("Thu chi trên máy", value: "\(preview.localTransactions)")
          LabeledContent("Thu chi trên iCloud", value: "\(preview.remoteTransactions)")
          LabeledContent("Bản ghi sửa đồng thời", value: "\(preview.conflicts.count)")
          Text(
            "Các thay đổi độc lập được gộp. Với bản ghi sửa đồng thời, bạn cần chọn bên ưu tiên. Chọn toàn bộ một sổ sẽ thay thế nội dung của bên còn lại."
          )
          .font(.footnote).foregroundStyle(.secondary)
          Picker("Cách hòa giải", selection: $resolution) {
            Text("Gộp khi không xung đột").tag(LedgerSyncResolution.merge)
            Text("Gộp, ưu tiên sửa trên máy").tag(LedgerSyncResolution.preferLocalChanges)
            Text("Gộp, ưu tiên sửa trên iCloud").tag(LedgerSyncResolution.preferRemoteChanges)
            Text("Dùng toàn bộ sổ trên máy").tag(LedgerSyncResolution.keepLocalLedger)
            Text("Dùng toàn bộ sổ trên iCloud").tag(LedgerSyncResolution.keepRemoteLedger)
          }
          if preview.requiresWholeLedgerChoice {
            Text("Các liên kết dữ liệu xung đột. Cần chọn toàn bộ một sổ hoặc hủy để kiểm tra lại.")
          }
          Button("Xác nhận đồng bộ") { confirmation = true }
          Button("Hủy xem trước", role: .cancel) { self.preview = nil }
        }
      }
      if busy { ProgressView("Đang đồng bộ") }
    }
    .navigationTitle("Đồng bộ iCloud")
    .disabled(busy || ledger.demoEnabled)
    .task { lastSync = await ledger.lastCloudSync() }
    .confirmationDialog(
      "Áp dụng dữ liệu đã chọn lên máy và iCloud?", isPresented: $confirmation,
      titleVisibility: .visible
    ) {
      Button("Đồng bộ theo lựa chọn", role: .destructive) { apply() }
      Button("Hủy", role: .cancel) {}
    } message: {
      Text(
        "Sổ hiện tại được giữ thành bản khôi phục cục bộ trước khi ghi. Thay đổi phát sinh sau khi xem trước sẽ yêu cầu kiểm tra lại."
      )
    }
    .ledgerError($message)
  }

  private func apply() {
    guard let preview else { return }
    Task {
      busy = true
      defer { busy = false }
      do {
        lastSync = try await ledger.applyCloudSync(previewID: preview.id, resolution: resolution)
        self.preview = nil
      } catch {
        self.preview = nil
        message = LedgerErrorMessage.text(for: error)
      }
    }
  }
}
