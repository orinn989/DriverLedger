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
          .foregroundStyle(LedgerStyle.secondaryText)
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
          LabeledContent("Chuyến xe trên máy", value: number(preview.localTrips))
          LabeledContent("Chuyến xe trên iCloud", value: number(preview.remoteTrips))
          LabeledContent("Thu chi trên máy", value: number(preview.localTransactions))
          LabeledContent("Thu chi trên iCloud", value: number(preview.remoteTransactions))
          LabeledContent("Phương tiện trên máy", value: number(preview.local.vehicles.count))
          LabeledContent("Phương tiện trên iCloud", value: number(preview.remote.vehicles.count))
          LabeledContent("Thanh toán trên máy", value: number(preview.local.payments.count))
          LabeledContent("Thanh toán trên iCloud", value: number(preview.remote.payments.count))
          LabeledContent("Bản ghi sửa đồng thời", value: number(preview.conflicts.count))
          ForEach(preview.conflicts) { conflict in
            VStack(alignment: .leading, spacing: 6) {
              Text("Thay đổi đồng thời").font(.headline)
              Text("Trên máy: \(summary(conflict, in: preview.local))")
              Text("Trên iCloud: \(summary(conflict, in: preview.remote))")
            }.accessibilityElement(children: .combine)
          }
          Text(
            "Các thay đổi độc lập được gộp. Với bản ghi sửa đồng thời, bạn cần chọn bên ưu tiên. Chọn toàn bộ một sổ sẽ thay thế nội dung của bên còn lại."
          )
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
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
            .disabled(!canApply(preview))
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

  private func number(_ value: Int) -> String {
    value.formatted(.number.locale(LedgerFormat.locale))
  }

  private func canApply(_ preview: LedgerSyncPreview) -> Bool {
    switch resolution {
    case .keepLocalLedger, .keepRemoteLedger: true
    case .merge: preview.conflicts.isEmpty && !preview.requiresWholeLedgerChoice
    case .preferLocalChanges, .preferRemoteChanges: !preview.requiresWholeLedgerChoice
    }
  }

  private func summary(_ conflict: LedgerMergeConflict, in snapshot: LedgerSnapshot) -> String {
    let id = conflict.recordID
    func route(_ id: UUID) -> String {
      snapshot.trips.first { $0.id == id }.map { "\($0.start) → \($0.destination)" } ?? "Chuyến xe"
    }
    func vehicle(_ id: UUID) -> String {
      snapshot.vehicles.first { $0.id == id }?.name ?? "Phương tiện"
    }
    switch conflict.entity {
    case .trips:
      return snapshot.trips.first { $0.id == id }.map {
        "Chuyến \($0.start) → \($0.destination), \($0.status.title), \($0.fare.formatted), hoa hồng \($0.commission.formatted), chi phí \($0.additionalExpense.formatted), boa \($0.tip.formatted)"
      } ?? "Đã xóa chuyến"
    case .transactions:
      return snapshot.transactions.first { $0.id == id }.map {
        "\($0.title), \($0.kind.title), \($0.amount.formatted)"
      } ?? "Đã xóa thu chi"
    case .categories:
      return snapshot.categories.first { $0.id == id }.map {
        "Danh mục \($0.name), \($0.kind.title)"
      } ?? "Đã xóa danh mục"
    case .assignments:
      guard let link = snapshot.assignments.first(where: { $0.id == id }) else {
        return "Đã bỏ danh mục"
      }
      let title = snapshot.transactions.first { $0.id == id }?.title ?? "Thu chi"
      let category = snapshot.categories.first { $0.id == link.categoryID }?.name ?? "Danh mục"
      return "\(title) → \(category)"
    case .settlements:
      return snapshot.settlements.first { $0.id == id }.map {
        "\(route(id)), \($0.mode == .withheld ? "hoa hồng khấu trừ" : "hoa hồng trả riêng")"
      } ?? "Đã bỏ điều khoản thanh toán"
    case .payments:
      return snapshot.payments.first { $0.id == id }.map {
        "\(route($0.tripID)), \($0.kind == .payout ? "nhận tiền" : "trả hoa hồng"), \($0.amount.formatted)"
      } ?? "Đã xóa thanh toán"
    case .vehicles:
      return snapshot.vehicles.first { $0.id == id }.map {
        "\($0.name), \($0.plate), \($0.odometerKilometers.formatted(.number.locale(LedgerFormat.locale))) km, \($0.isArchived ? "đã lưu trữ" : "đang dùng")"
      } ?? "Đã xóa xe"
    case .tripVehicles:
      return snapshot.tripVehicles.first { $0.id == id }.map {
        "\(route(id)) → \(vehicle($0.vehicleID))"
      } ?? "Đã bỏ gán xe cho chuyến"
    case .transactionVehicles:
      return snapshot.transactionVehicles.first { $0.id == id }.map {
        "\(snapshot.transactions.first { $0.id == id }?.title ?? "Thu chi") → \(vehicle($0.vehicleID))"
      } ?? "Đã bỏ gán xe cho thu chi"
    case .maintenance:
      return snapshot.maintenance.first { $0.id == id }.map {
        "Bảo dưỡng \(vehicle($0.vehicleID)), \($0.odometerKilometers.formatted(.number.locale(LedgerFormat.locale))) km, \($0.notes)"
      } ?? "Đã xóa bảo dưỡng"
    case .deadlines:
      return snapshot.deadlines.first { $0.id == id }.map {
        "\($0.title), \(LedgerFormat.date($0.dueDate, style: .dateTime.day().month().year())), \($0.isCompleted ? "đã xử lý" : "chưa xử lý")"
      } ?? "Đã xóa hạn xe"
    }
  }
}
