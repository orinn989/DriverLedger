import DriveLedgerDomain
import SwiftUI

struct VehiclesView: View {
  @Environment(LedgerViewModel.self) private var ledger
  @State private var adding = false
  @State private var showArchived = false

  var body: some View {
    List {
      Toggle("Hiện xe đã lưu trữ", isOn: $showArchived)
      let vehicles = ledger.presentation?.snapshot.vehicles ?? []
      if vehicles.isEmpty {
        LedgerEmptyState(
          title: "Chưa có phương tiện", icon: "car.2",
          description: "Thêm xe để theo dõi chi phí, bảo dưỡng và các hạn cần nhớ.")
      }
      ForEach(vehicles.filter { showArchived || !$0.isArchived }.sorted { $0.name < $1.name }) {
        vehicle in
        NavigationLink {
          VehicleDetailView(vehicleID: vehicle.id)
        } label: {
          VStack(alignment: .leading, spacing: 4) {
            Text(vehicle.name).font(.headline)
            if !vehicle.plate.isEmpty {
              Text(vehicle.plate).foregroundStyle(LedgerStyle.secondaryText)
            }
            if vehicle.isArchived { Text("Đã lưu trữ").font(.caption) }
          }
        }
      }
    }
    .navigationTitle("Phương tiện")
    .toolbar {
      Button("Thêm", systemImage: "plus") { adding = true }.accessibilityIdentifier("addVehicle")
    }
    .sheet(isPresented: $adding) { VehicleEditorView() }
  }
}
struct VehicleDetailView: View {
  let vehicleID: UUID
  @Environment(LedgerViewModel.self) private var ledger
  @State private var editing = false
  @State private var maintenance = false
  @State private var expense = false
  @State private var addingDeadline = false
  @State private var editingDeadline: VehicleDeadline?
  @State private var deletingDeadline: VehicleDeadline?
  @State private var archive = false
  @State private var message: String?

  var body: some View {
    let snapshot = ledger.presentation?.snapshot ?? .empty
    Group {
      if let vehicle = snapshot.vehicles.first(where: { $0.id == vehicleID }) {
        List {
          Section("Thông tin xe") {
            RecordDetailRow(title: "Tên xe", value: vehicle.name)
            RecordDetailRow(
              title: "Biển số", value: vehicle.plate.isEmpty ? "Chưa ghi nhận" : vehicle.plate)
            RecordDetailRow(
              title: "Đồng hồ km",
              value:
                "\(vehicle.odometerKilometers.formatted(.number.locale(LedgerFormat.locale))) km")
          }
          if let filtered = try? LedgerVehicleValidation(snapshot: snapshot).snapshot(
            for: vehicleID),
            let presentation = try? LedgerPresentation(
              snapshot: filtered, asOf: ledger.presentation?.asOf ?? Date())
          {
            Section("Tháng này · dữ liệu đã gán cho xe") {
              RecordDetailRow(
                title: "Lợi nhuận vận hành",
                value: VND.formatted(presentation.report(for: .thisMonth).summary.profit))
              RecordDetailRow(
                title: "Tổng chi phí và hoa hồng",
                value: VND.formatted(presentation.report(for: .thisMonth).summary.totalCosts))
              RecordDetailRow(
                title: "Còn phải thu",
                value: VND.formatted(presentation.cash(for: .thisMonth).receivable))
            }
          }
          Section("Bảo dưỡng") {
            let entries = snapshot.maintenance.filter { $0.vehicleID == vehicleID }.sorted {
              left, right in
              let leftDate = snapshot.transactions.first { $0.id == left.id }?.date ?? .distantPast
              let rightDate =
                snapshot.transactions.first { $0.id == right.id }?.date ?? .distantPast
              return leftDate == rightDate
                ? left.id.uuidString < right.id.uuidString : leftDate > rightDate
            }
            if entries.isEmpty {
              Text("Chưa có lần bảo dưỡng").foregroundStyle(LedgerStyle.secondaryText)
            }
            ForEach(entries) { entry in
              if let transaction = snapshot.transactions.first(where: { $0.id == entry.id }) {
                VStack(alignment: .leading, spacing: 5) {
                  Text(transaction.title).font(.headline)
                  Text(
                    "\(entry.odometerKilometers.formatted(.number.locale(LedgerFormat.locale))) km · \(transaction.amount.formatted)"
                  )
                  Text(LedgerFormat.date(transaction.date, style: .dateTime.day().month().year()))
                    .foregroundStyle(LedgerStyle.secondaryText)
                  if !entry.notes.isEmpty { Text(entry.notes).font(.footnote) }
                }.accessibilityElement(children: .combine)
              }
            }
            if !vehicle.isArchived { Button("Thêm bảo dưỡng") { maintenance = true } }
          }
          Section("Chi phí xe") {
            let ids = Set(
              snapshot.transactionVehicles.filter { $0.vehicleID == vehicleID }.map(\.transactionID)
            )
            ForEach(
              snapshot.transactions.filter { ids.contains($0.id) }.sorted { $0.date > $1.date }
            ) { transaction in
              NavigationLink {
                TransactionDetailView(
                  transaction: transaction, demoEnabled: false,
                  categories: snapshot.categories,
                  categoryID: snapshot.assignments.first { $0.id == transaction.id }?.categoryID,
                  save: { try await ledger.save(transaction: $0, categoryID: $1) },
                  delete: { try await ledger.deleteTransaction(id: $0) })
              } label: {
                TransactionRow(transaction: transaction)
              }
            }
            if !vehicle.isArchived { Button("Ghi chi phí xe") { expense = true } }
          }
          Section("Các hạn cần nhớ") {
            ForEach(
              snapshot.deadlines.filter { $0.vehicleID == vehicleID }.sorted {
                $0.dueDate < $1.dueDate
              }
            ) { deadline in
              Button {
                editingDeadline = deadline
              } label: {
                VStack(alignment: .leading, spacing: 4) {
                  Text(deadline.title).font(.headline)
                  Text(LedgerFormat.date(deadline.dueDate, style: .dateTime.day().month().year()))
                  if deadline.isCompleted {
                    Text("Đã xử lý")
                  } else if let days = deadline.daysRemaining(
                    asOf: ledger.presentation?.asOf ?? Date())
                  {
                    Text(days < 0 ? "Quá hạn \(-days) ngày" : "Còn \(days) ngày")
                      .foregroundStyle(days < 0 ? LedgerStyle.cost : LedgerStyle.secondaryText)
                  }
                }.foregroundStyle(.primary)
              }
              .swipeActions { Button("Xóa", role: .destructive) { deletingDeadline = deadline } }
              if !deadline.isCompleted, !vehicle.isArchived {
                DeadlineReminderRow(deadline: deadline)
              }
            }
            if !vehicle.isArchived { Button("Thêm hạn cần nhớ") { addingDeadline = true } }
          }
          Section {
            Button(vehicle.isArchived ? "Khôi phục xe" : "Lưu trữ xe") { archive = true }
          } footer: {
            Text("Lưu trữ giữ nguyên lịch sử chuyến xe, bảo dưỡng và thu chi.")
          }
        }
        .toolbar { Button("Sửa") { editing = true } }
        .sheet(isPresented: $editing) { VehicleEditorView(vehicle: vehicle) }
        .sheet(isPresented: $maintenance) {
          VehicleExpenseEditorView(vehicle: vehicle, isMaintenance: true)
        }
        .sheet(isPresented: $expense) {
          VehicleExpenseEditorView(vehicle: vehicle, isMaintenance: false)
        }
        .sheet(isPresented: $addingDeadline) { DeadlineEditorView(vehicleID: vehicleID) }
        .sheet(item: $editingDeadline) { DeadlineEditorView(vehicleID: vehicleID, deadline: $0) }
        .confirmationDialog(
          "Đổi trạng thái lưu trữ xe?", isPresented: $archive, titleVisibility: .visible
        ) {
          Button(vehicle.isArchived ? "Khôi phục xe" : "Lưu trữ xe") {
            Task {
              do {
                try await ledger.save(
                  vehicle: .init(
                    id: vehicle.id, name: vehicle.name, plate: vehicle.plate,
                    odometerKilometers: vehicle.odometerKilometers, isArchived: !vehicle.isArchived)
                )
              } catch { message = LedgerErrorMessage.text(for: error) }
            }
          }
          Button("Hủy", role: .cancel) {}
        }
      } else {
        LedgerEmptyState(
          title: "Không tìm thấy xe", icon: "car",
          description: "Vui lòng quay lại danh sách phương tiện.")
      }
    }
    .navigationTitle("Chi tiết phương tiện")
    .navigationBarTitleDisplayMode(.inline)
    .confirmationDialog(
      "Xóa hạn cần nhớ?",
      isPresented: Binding(
        get: { deletingDeadline != nil }, set: { if !$0 { deletingDeadline = nil } }),
      titleVisibility: .visible
    ) {
      Button("Xóa hạn", role: .destructive) {
        if let deletingDeadline {
          Task {
            do { try await ledger.deleteDeadline(id: deletingDeadline.id) } catch {
              message = LedgerErrorMessage.text(for: error)
            }
            self.deletingDeadline = nil
          }
        }
      }
      Button("Hủy", role: .cancel) { deletingDeadline = nil }
    }
    .ledgerError($message)
  }
}
private struct VehicleEditorView: View {
  let vehicle: LedgerVehicle?
  @Environment(LedgerViewModel.self) private var ledger
  @Environment(\.dismiss) private var dismiss
  @State private var name: String
  @State private var id: UUID
  @State private var plate: String
  @State private var odometer: String
  @State private var saving = false
  @State private var message: String?

  init(vehicle: LedgerVehicle? = nil) {
    self.vehicle = vehicle
    _id = State(initialValue: vehicle?.id ?? UUID())
    _name = State(initialValue: vehicle?.name ?? "")
    _plate = State(initialValue: vehicle?.plate ?? "")
    _odometer = State(initialValue: String(vehicle?.odometerKilometers ?? 0))
  }

  var body: some View {
    NavigationStack {
      Form {
        TextField("Tên xe", text: $name).accessibilityIdentifier("vehicleName")
        TextField("Biển số (tùy chọn)", text: $plate).textInputAutocapitalization(.characters)
        LabeledContent("Đồng hồ km") {
          TextField("0", text: $odometer).keyboardType(.numberPad).multilineTextAlignment(.trailing)
        }
      }.disabled(saving)
        .navigationTitle(vehicle == nil ? "Thêm phương tiện" : "Sửa phương tiện")
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Hủy") { dismiss() }.disabled(saving)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Lưu") {
              Task {
                saving = true
                defer { saving = false }
                do {
                  try await ledger.save(
                    vehicle: .init(
                      id: id, name: name, plate: plate,
                      odometerKilometers: VND.parseInput(odometer).amount,
                      isArchived: vehicle?.isArchived ?? false))
                  dismiss()
                } catch { message = LedgerErrorMessage.text(for: error) }
              }
            }.disabled(saving).accessibilityIdentifier("saveVehicle")
          }
        }.interactiveDismissDisabled().ledgerError($message)
    }.ledgerPrivacyProtection()
  }
}
private struct VehicleExpenseEditorView: View {
  let vehicle: LedgerVehicle
  let isMaintenance: Bool
  @Environment(LedgerViewModel.self) private var ledger
  @Environment(\.dismiss) private var dismiss
  @State private var id = UUID()
  @State private var title: String
  @State private var amount = "0"
  @State private var date = Date()
  @State private var odometer: String
  @State private var notes = ""
  @State private var categoryID: UUID?
  @State private var saving = false
  @State private var message: String?

  init(vehicle: LedgerVehicle, isMaintenance: Bool) {
    self.vehicle = vehicle
    self.isMaintenance = isMaintenance
    _title = State(initialValue: isMaintenance ? "Bảo dưỡng" : "")
    _odometer = State(initialValue: String(vehicle.odometerKilometers))
  }

  var body: some View {
    NavigationStack {
      Form {
        TextField("Nội dung", text: $title)
        LabeledContent("Số tiền (VND)") {
          TextField("0", text: $amount).keyboardType(.numberPad).multilineTextAlignment(.trailing)
            .accessibilityIdentifier("vehicleExpenseAmount")
        }
        DatePicker("Ngày thực chi", selection: $date)
        Picker("Danh mục", selection: $categoryID) {
          Text("Chưa phân loại").tag(Optional<UUID>.none)
          ForEach((ledger.presentation?.snapshot.categories ?? []).filter { $0.kind == .expense }) {
            Text($0.name).tag(Optional($0.id))
          }
        }
        if isMaintenance {
          LabeledContent("Đồng hồ km") {
            TextField("0", text: $odometer).keyboardType(.numberPad).multilineTextAlignment(
              .trailing)
          }
          TextField("Ghi chú", text: $notes, axis: .vertical)
        }
        Text(
          "Khoản này được ghi một lần vào Thu chi và gắn với xe. Không nhập lại thành khoản chi khác."
        ).font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
      }.disabled(saving)
        .navigationTitle(isMaintenance ? "Thêm bảo dưỡng" : "Ghi chi phí xe")
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Hủy") { dismiss() }.disabled(saving)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Lưu") {
              Task {
                saving = true
                defer { saving = false }
                do {
                  let transaction = LedgerTransaction(
                    id: id, title: title, kind: .expense, amount: try VND.parseInput(amount),
                    date: date)
                  try await ledger.saveVehicleExpense(
                    transaction: transaction, vehicleID: vehicle.id, categoryID: categoryID,
                    maintenanceOdometer: isMaintenance ? VND.parseInput(odometer).amount : nil,
                    notes: notes)
                  dismiss()
                } catch { message = LedgerErrorMessage.text(for: error) }
              }
            }.disabled(saving)
          }
        }.interactiveDismissDisabled().ledgerError($message)
    }.ledgerPrivacyProtection()
  }
}
private struct DeadlineEditorView: View {
  let vehicleID: UUID
  let deadline: VehicleDeadline?
  @Environment(LedgerViewModel.self) private var ledger
  @Environment(\.dismiss) private var dismiss
  @State private var title: String
  @State private var id: UUID
  @State private var kind: VehicleDeadlineKind
  @State private var date: Date
  @State private var completed: Bool
  @State private var saving = false
  @State private var message: String?

  init(vehicleID: UUID, deadline: VehicleDeadline? = nil) {
    self.vehicleID = vehicleID
    self.deadline = deadline
    _id = State(initialValue: deadline?.id ?? UUID())
    _title = State(initialValue: deadline?.title ?? "")
    _kind = State(initialValue: deadline?.kind ?? .insurance)
    _date = State(initialValue: deadline?.dueDate ?? Date())
    _completed = State(initialValue: deadline?.isCompleted ?? false)
  }

  var body: some View {
    NavigationStack {
      Form {
        TextField("Tên hạn cần nhớ", text: $title)
        Picker("Loại", selection: $kind) {
          ForEach(VehicleDeadlineKind.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        DatePicker("Ngày đến hạn", selection: $date, displayedComponents: .date)
        Toggle("Đã xử lý", isOn: $completed)
      }.disabled(saving)
        .navigationTitle("Hạn cần nhớ")
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Hủy") { dismiss() }.disabled(saving)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("Lưu") {
              Task {
                saving = true
                defer { saving = false }
                do {
                  try await ledger.save(
                    deadline: .init(
                      id: id, vehicleID: vehicleID,
                      title: title, kind: kind, dueDate: date, isCompleted: completed))
                  dismiss()
                } catch { message = LedgerErrorMessage.text(for: error) }
              }
            }.disabled(saving)
          }
        }.interactiveDismissDisabled().ledgerError($message)
    }.ledgerPrivacyProtection()
  }
}
struct TripVehicleAssignmentView: View {
  let tripID: UUID
  @Environment(LedgerViewModel.self) private var ledger
  @Environment(\.dismiss) private var dismiss
  @State private var selected: UUID?
  @State private var saving = false
  @State private var message: String?

  var body: some View {
    let snapshot = ledger.presentation?.snapshot ?? .empty
    let current = snapshot.tripVehicles.first { $0.tripID == tripID }?.vehicleID
    Form {
      Picker("Phương tiện", selection: $selected) {
        Text("Chưa gán xe").tag(Optional<UUID>.none)
        ForEach(snapshot.vehicles.filter { !$0.isArchived || $0.id == current }) {
          Text($0.name).tag(Optional($0.id))
        }
      }
      Text("Báo cáo theo xe chỉ tính chuyến và khoản thu chi đã gán cho xe đó.").font(.footnote)
        .foregroundStyle(LedgerStyle.secondaryText)
      Button("Lưu phương tiện") {
        Task {
          saving = true
          defer { saving = false }
          do {
            try await ledger.assignTrip(id: tripID, vehicleID: selected)
            dismiss()
          } catch { message = LedgerErrorMessage.text(for: error) }
        }
      }.disabled(saving || selected == current)
    }
    .navigationTitle("Phương tiện chuyến xe")
    .onAppear { selected = current }
    .ledgerError($message)
  }
}
private struct DeadlineReminderRow: View {
  let deadline: VehicleDeadline
  @Environment(LedgerViewModel.self) private var ledger
  @State private var enabled = false
  @State private var busy = false
  @State private var message: String?

  var body: some View {
    Button(
      enabled ? "Tắt nhắc hạn" : "Nhắc trước 7 ngày, lúc 8 giờ",
      systemImage: enabled ? "bell.slash" : "bell.badge"
    ) {
      Task {
        busy = true
        defer { busy = false }
        do {
          try await ledger.setReminder(deadline: deadline, enabled: !enabled)
          enabled = await ledger.reminderEnabled(deadlineID: deadline.id)
        } catch { message = LedgerErrorMessage.text(for: error) }
      }
    }
    .disabled(busy || ledger.demoEnabled)
    .task(id: deadline.id) { enabled = await ledger.reminderEnabled(deadlineID: deadline.id) }
    .ledgerError($message)
  }
}
