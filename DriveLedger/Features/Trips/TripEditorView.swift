import DriveLedgerDomain
import SwiftUI

typealias TripSaveAction = @MainActor (Trip) async throws -> Void
typealias TripDeleteAction = @MainActor (UUID) async throws -> Void
private enum RouteInputTool: Hashable, Identifiable {
  case voiceStart, voiceDestination, mapStart, mapDestination
  var id: Self { self }
}
struct TripEditorView: View {
  let save: TripSaveAction
  private let original: TripDraft
  private let isNew: Bool
  @Environment(\.dismiss) private var dismiss
  @State private var draft: TripDraft
  @State private var saving = false
  @State private var message: String?
  @State private var discard = false
  @State private var routeTool: RouteInputTool?

  init(trip: Trip? = nil, save: @escaping TripSaveAction) {
    let draft = TripDraft(trip: trip)
    original = draft
    isNew = trip == nil
    _draft = State(initialValue: draft)
    self.save = save
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Hành trình") {
          routeField("Điểm đón", text: $draft.start, id: "tripStart", isStart: true)
          routeField("Điểm đến", text: $draft.destination, id: "tripDestination", isStart: false)
          DatePicker("Khởi hành", selection: $draft.startedAt)
          if draft.status == .completed {
            DatePicker("Kết thúc", selection: $draft.endedAt)
          }
          TextField("Quãng đường (km, tùy chọn)", text: $draft.distance)
            .keyboardType(.decimalPad)
        }
        Section("Thông tin chuyến") {
          Picker("Nền tảng", selection: $draft.platform) {
            ForEach(TripPlatform.allCases, id: \.self) { platform in
              Text(platform.title).tag(platform)
            }
          }
          Picker("Trạng thái", selection: $draft.status) {
            ForEach(TripStatus.allCases, id: \.self) { status in
              Text(status.title).tag(status)
            }
          }
        }
        Section {
          amountField("Giá cước", text: $draft.fare, id: "tripFare")
          amountField("Tiền boa", text: $draft.tip, id: "tripTip")
          amountField("Hoa hồng", text: $draft.commission, id: "tripCommission")
          amountField("Chi phí đã trả", text: $draft.additionalExpense, id: "tripExpense")
        } header: {
          Text("Số tiền (VND)")
        } footer: {
          Text(
            "Nhập số đồng nguyên. Ví dụ: 150000 hoặc 150.000. Chỉ chuyến hoàn thành được tính vào báo cáo."
          )
        }
      }
      .disabled(saving)
      .navigationTitle(isNew ? "Thêm chuyến xe" : "Sửa chuyến xe")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Hủy") {
            if draft == original { dismiss() } else { discard = true }
          }
          .disabled(saving)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Lưu") { Task { await submit() } }
            .disabled(saving)
            .accessibilityIdentifier("saveTrip")
        }
      }
      .interactiveDismissDisabled(draft != original || saving)
      .confirmationDialog(
        "Bỏ các thay đổi chưa lưu?", isPresented: $discard, titleVisibility: .visible
      ) {
        Button("Bỏ thay đổi", role: .destructive) { dismiss() }
        Button("Tiếp tục sửa", role: .cancel) {}
      }
      .alert(
        "Chưa thể lưu chuyến xe",
        isPresented: Binding(
          get: { message != nil }, set: { if !$0 { message = nil } })
      ) {
        Button("Đóng", role: .cancel) {}
      } message: {
        Text(message ?? "")
      }
    }.ledgerPrivacyProtection()
      .environment(\.locale, LedgerFormat.locale)
      .environment(\.calendar, LedgerCalendar.vietnam)
      .environment(\.timeZone, LedgerCalendar.vietnam.timeZone)
      .sheet(item: $routeTool) { tool in
        switch tool {
        case .voiceStart, .voiceDestination:
          VoiceInputSheet { applyRoute($0, tool: tool) }
        case .mapStart, .mapDestination:
          MapLookupSheet(query: tool == .mapStart ? draft.start : draft.destination) {
            applyRoute($0, tool: tool)
          }
        }
      }
  }

  private func routeField(_ title: String, text: Binding<String>, id: String, isStart: Bool)
    -> some View
  {
    HStack {
      TextField(title, text: text).autocorrectionDisabled().accessibilityIdentifier(id)
      Menu {
        Button("Đọc tiếng Việt", systemImage: "mic") {
          routeTool = isStart ? .voiceStart : .voiceDestination
        }
        Button("Tìm trên bản đồ", systemImage: "map") {
          routeTool = isStart ? .mapStart : .mapDestination
        }
      } label: {
        Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
      }
      .accessibilityLabel("Cách nhập \(title.lowercased())")
    }
  }

  private func applyRoute(_ text: String, tool: RouteInputTool) {
    if tool == .voiceStart || tool == .mapStart {
      draft.start = text
    } else {
      draft.destination = text
    }
  }

  private func amountField(_ title: String, text: Binding<String>, id: String) -> some View {
    LabeledContent(title) {
      TextField("0", text: text)
        .keyboardType(.numberPad)
        .multilineTextAlignment(.trailing)
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }
  }

  @MainActor
  private func submit() async {
    saving = true
    defer { saving = false }
    do {
      try await save(draft.makeTrip())
      dismiss()
    } catch {
      message = LedgerErrorMessage.text(for: error)
    }
  }
}
enum LedgerErrorMessage {
  static func text(for error: any Error) -> String {
    switch error {
    case LedgerInputError.requiredRoute:
      "Vui lòng nhập điểm đón và điểm đến."
    case LedgerInputError.invalidAmount, LedgerError.negativeAmount:
      "Số tiền phải là số đồng nguyên không âm. Ví dụ: 150000 hoặc 150.000."
    case LedgerInputError.invalidDates:
      "Giờ kết thúc phải từ giờ khởi hành trở đi."
    case LedgerInputError.invalidDistance, LedgerError.invalidDistance:
      "Quãng đường phải là số không âm, ví dụ 12,5."
    case LedgerError.amountOverflow:
      "Số tiền hoặc tổng số tiền vượt giới hạn cho phép."
    case LedgerInputError.readOnly:
      "Tắt chế độ demo để chỉnh sửa sổ thu chi của bạn."
    case LedgerInputError.requiredTitle:
      "Vui lòng nhập nội dung thu chi."
    case LedgerInputError.invalidDate:
      "Ngày ghi nhận không hợp lệ."
    case LedgerInputError.storeUnavailable:
      "Chưa thể mở sổ thu chi cục bộ. Vui lòng tải lại và thử lại."
    case LedgerSettlementError.overpayment:
      "Số tiền vượt quá số còn phải thu hoặc phải trả. Kiểm tra lịch sử thanh toán trước khi sửa chuyến."
    case LedgerSettlementError.incompatibleCommissionMode:
      "Cách trả hoa hồng không phù hợp với số tiền hoặc lịch sử thanh toán hiện có."
    case LedgerSettlementError.invalidCategory:
      "Danh mục cần có tên riêng và cùng loại thu hoặc chi với giao dịch."
    case LedgerSettlementError.invalidPayment, LedgerSettlementError.incompleteTrip:
      "Chỉ ghi thanh toán từ lúc chuyến hoàn thành trở đi."
    case LedgerVehicleError.invalidVehicle:
      "Vui lòng kiểm tra tên xe, biển số không trùng và chỉ số km không âm. Xe đã lưu trữ không nhận dữ liệu mới."
    case LedgerVehicleError.invalidMaintenance:
      "Chỉ số km phải phù hợp với lịch sử bảo dưỡng và đồng hồ xe. Khoản bảo dưỡng phải là khoản chi."
    case LedgerVehicleError.invalidDeadline:
      "Vui lòng nhập tên hạn cần nhớ và ngày hợp lệ."
    case LedgerVehicleError.invalidAssignment, LedgerVehicleError.missingVehicle:
      "Không tìm thấy phương tiện hoặc dữ liệu cần gán. Vui lòng tải lại."
    case LedgerCapabilityError.notificationsDenied:
      "Chưa có quyền thông báo. Bạn có thể cấp quyền cho DriveLedger trong Cài đặt."
    case LedgerCapabilityError.deadlineExpired:
      "Hạn này đã được xử lý, đã qua hạn hoặc không còn thời điểm phù hợp để nhắc."
    case LedgerCapabilityError.tooManyReminders:
      "Đã bật 60 nhắc hạn. Tắt bớt một nhắc hạn trước khi thêm."
    case LedgerCapabilityError.unavailable:
      "Tính năng này chưa khả dụng trong cấu hình hiện tại."
    case LedgerArchiveError.tooLarge:
      "File vượt giới hạn 50 MB. Dữ liệu hiện tại chưa bị thay đổi."
    case LedgerArchiveError.unsupportedVersion:
      "Phiên bản bản sao chưa được hỗ trợ. Hãy dùng bản DriveLedger tương thích."
    case LedgerArchiveError.invalidBackup:
      "File không phải bản sao hợp lệ hoặc chứa dữ liệu không nhất quán. Sổ hiện tại được giữ nguyên."
    case LedgerArchiveError.unresolvedConflicts:
      "Không thể gộp vì các bản ghi liên quan xung đột. Kiểm tra file hoặc chọn thay thế sau khi giữ bản sao hiện tại."
    case LedgerArchiveError.staleSnapshot:
      "Sổ đã thay đổi trong lúc bạn xem dữ liệu. Vui lòng tải lại và kiểm tra trước khi xác nhận."
    case LedgerArchiveError.cloudNotConfigured:
      "Đồng bộ iCloud chưa được bật trong bản ứng dụng này. Bạn vẫn có thể sao lưu bằng file."
    case LedgerSyncError.accountUnavailable:
      "Chưa có tài khoản iCloud khả dụng. Sổ trên máy vẫn được giữ nguyên."
    case LedgerSyncError.networkUnavailable:
      "Chưa thể kết nối iCloud. Bạn có thể tiếp tục ghi sổ và thử đồng bộ lại khi có mạng."
    case LedgerSyncError.serverChanged, LedgerSyncError.previewExpired:
      "Dữ liệu hoặc bản xem trước đã đổi. Hãy kiểm tra iCloud lại trước khi xác nhận."
    case LedgerSyncError.quotaExceeded:
      "Dung lượng iCloud không đủ để lưu sổ. Giải phóng dung lượng rồi kiểm tra lại."
    case LedgerSyncError.unavailable:
      "Chưa thể hoàn tất đồng bộ iCloud. Giữ bản sao local và kiểm tra lại sau."
    default:
      "Không thể lưu dữ liệu. Dữ liệu đã nhập vẫn được giữ để bạn thử lại."
    }
  }
}
