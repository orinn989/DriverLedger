import DriveLedgerDomain
import SwiftUI

struct TripsView: View {
  let trips: [Trip]
  let demoEnabled: Bool
  var save: TripSaveAction? = nil
  var delete: TripDeleteAction? = nil
  @State private var adding = false
  @State private var query = TripQuery()

  var body: some View {
    let filtered = query.apply(to: trips)
    List {
      if demoEnabled { Section { DemoBanner() } }
      if filtered.isEmpty {
        LedgerEmptyState(
          title: trips.isEmpty ? "Chưa có chuyến xe" : "Không tìm thấy chuyến xe", icon: "car.side",
          description: trips.isEmpty
            ? "Nhấn Thêm để ghi chuyến xe đầu tiên." : "Thử thay đổi nội dung tìm kiếm hoặc bộ lọc."
        )
      } else {
        ForEach(filtered) { trip in
          NavigationLink {
            TripDetailView(trip: trip, demoEnabled: demoEnabled, save: save, delete: delete)
          } label: {
            TripRow(trip: trip)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .searchable(text: $query.text, prompt: "Tìm điểm đón hoặc điểm đến")
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Menu("Bộ lọc", systemImage: "line.3.horizontal.decrease.circle") {
          Picker("Trạng thái", selection: $query.status) {
            Text("Tất cả trạng thái").tag(Optional<TripStatus>.none)
            ForEach(TripStatus.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
          }
          Picker("Nền tảng", selection: $query.platform) {
            Text("Tất cả nền tảng").tag(Optional<TripPlatform>.none)
            ForEach(TripPlatform.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
          }
          Picker("Sắp xếp", selection: $query.order) {
            Text("Mới nhất").tag(TripSortOrder.newest)
            Text("Cũ nhất").tag(TripSortOrder.oldest)
            Text("Giá cước cao nhất").tag(TripSortOrder.highestFare)
          }
          Button("Xóa bộ lọc") { query = TripQuery() }
        }
      }
      if !demoEnabled, save != nil {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Thêm", systemImage: "plus") { adding = true }
            .accessibilityIdentifier("addTrip")
        }
      }
    }
    .sheet(isPresented: $adding) {
      if let save { TripEditorView(save: save) }
    }
  }
}
struct TripRow: View {
  let trip: Trip
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let layout =
      dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))

    layout {
      VStack(alignment: .leading, spacing: 4) {
        Text("\(trip.start) → \(trip.destination)")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
          .accessibilityLabel("Từ \(trip.start) đến \(trip.destination)")
        Text("\(trip.platform.title) · \(trip.status.title)")
          .font(.caption)
          .foregroundStyle(LedgerStyle.secondaryText)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if trip.status == .completed {
        Text(trip.fare.formatted)
          .font(.subheadline.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(.primary)
      }
    }
    .padding(.vertical, 3)
    .accessibilityElement(children: .combine)
  }
}
struct TripDetailView: View {
  let trip: Trip
  let demoEnabled: Bool
  var save: TripSaveAction? = nil
  var delete: TripDeleteAction? = nil
  @Environment(\.dismiss) private var dismiss
  @State private var editing = false
  @State private var confirmDelete = false
  @State private var deleting = false
  @State private var message: String?
  @State private var editedTrip: Trip?

  var body: some View {
    let trip = editedTrip ?? self.trip
    List {
      if demoEnabled {
        Section { DemoBanner() }
      }
      Section("Hành trình") {
        RecordDetailRow(title: "Điểm đón", value: trip.start)
        RecordDetailRow(title: "Điểm đến", value: trip.destination)
        RecordDetailRow(
          title: "Khởi hành",
          value: LedgerFormat.date(trip.startedAt, style: .dateTime.day().month().hour().minute())
        )
        if let endedAt = trip.endedAt {
          RecordDetailRow(
            title: "Kết thúc",
            value: LedgerFormat.date(endedAt, style: .dateTime.day().month().hour().minute())
          )
        }
        if let distance = trip.distanceKilometers {
          RecordDetailRow(title: "Quãng đường", value: LedgerFormat.distance(distance))
        }
      }
      Section("Thông tin chuyến") {
        RecordDetailRow(title: "Nền tảng", value: trip.platform.title)
        RecordDetailRow(title: "Trạng thái", value: trip.status.title)
        RecordDetailRow(title: "Giá cước", value: trip.fare.formatted)
        RecordDetailRow(title: "Tiền boa", value: trip.tip.formatted)
        RecordDetailRow(title: "Hoa hồng", value: trip.commission.formatted)
        RecordDetailRow(title: "Chi phí phát sinh", value: trip.additionalExpense.formatted)
      }
      if !demoEnabled, save != nil {
        Section("Thanh toán") {
          NavigationLink {
            TripVehicleAssignmentView(tripID: trip.id)
          } label: {
            Label("Phương tiện của chuyến", systemImage: "car.2")
          }
          NavigationLink {
            TripSettlementView(tripID: trip.id)
          } label: {
            Label("Thanh toán và công nợ", systemImage: "banknote")
          }
          .accessibilityIdentifier("tripSettlement")
        }
      }
    }
    .navigationTitle("Chi tiết chuyến xe")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if !demoEnabled, save != nil {
        Button("Sửa") { editing = true }
          .accessibilityIdentifier("editTrip")
      }
    }
    .safeAreaInset(edge: .bottom) {
      if !demoEnabled, delete != nil {
        Button("Xóa chuyến xe", role: .destructive) { confirmDelete = true }
          .frame(maxWidth: .infinity, minHeight: LedgerStyle.minimumTouchHeight)
          .background(.regularMaterial)
          .disabled(deleting)
      }
    }
    .sheet(isPresented: $editing) {
      if let save {
        TripEditorView(trip: trip) { updated in
          try await save(updated)
          editedTrip = updated
        }
      }
    }
    .confirmationDialog(
      "Xóa chuyến xe này?", isPresented: $confirmDelete, titleVisibility: .visible
    ) {
      Button("Xóa chuyến xe", role: .destructive) {
        Task {
          deleting = true
          defer { deleting = false }
          do {
            try await delete?(trip.id)
            dismiss()
          } catch { message = "Không thể xóa chuyến xe. Vui lòng thử lại." }
        }
      }
      .accessibilityIdentifier("confirmDeleteTrip")
      Button("Hủy", role: .cancel) {}
    } message: {
      Text("Chuyến xe sẽ bị xóa khỏi sổ thu chi và báo cáo.")
    }
    .alert(
      "Chưa thể xóa",
      isPresented: Binding(
        get: { message != nil }, set: { if !$0 { message = nil } })
    ) {
      Button("Đóng", role: .cancel) {}
    } message: {
      Text(message ?? "")
    }
  }
}
