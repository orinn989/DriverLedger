import DriveLedgerDomain
import SwiftUI

struct TransactionsView: View {
  let transactions: [LedgerTransaction]
  let demoEnabled: Bool
  var categories: [LedgerCategory] = []
  var assignments: [TransactionCategoryAssignment] = []
  var save: TransactionSaveAction? = nil
  var delete: TransactionDeleteAction? = nil
  @State private var adding = false
  @State private var query = TransactionQuery()

  var body: some View {
    List {
      if demoEnabled { Section { DemoBanner() } }
      if query.apply(to: transactions, assignments: assignments).isEmpty {
        LedgerEmptyState(
          title: transactions.isEmpty ? "Chưa có khoản thu chi" : "Không tìm thấy thu chi",
          icon: "wallet.bifold",
          description: transactions.isEmpty
            ? "Nhấn Thêm để ghi khoản thu chi độc lập." : "Thử thay đổi bộ lọc hoặc tìm kiếm."
        )
      } else {
        ForEach(query.apply(to: transactions, assignments: assignments)) { transaction in
          NavigationLink {
            TransactionDetailView(
              transaction: transaction, demoEnabled: demoEnabled, categories: categories,
              categoryID: assignments.first { $0.transactionID == transaction.id }?.categoryID,
              save: save, delete: delete)
          } label: {
            TransactionRow(transaction: transaction)
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .searchable(text: $query.text, prompt: "Tìm nội dung thu chi")
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Menu("Bộ lọc", systemImage: "line.3.horizontal.decrease.circle") {
          Picker("Loại", selection: $query.kind) {
            Text("Tất cả thu chi").tag(Optional<TransactionKind>.none)
            ForEach(TransactionKind.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
          }
          Picker("Danh mục", selection: $query.categoryID) {
            Text("Tất cả danh mục").tag(Optional<UUID>.none)
            ForEach(categories) { Text($0.name).tag(Optional($0.id)) }
          }
          Picker("Sắp xếp", selection: $query.order) {
            Text("Mới nhất").tag(TransactionSortOrder.newest)
            Text("Cũ nhất").tag(TransactionSortOrder.oldest)
            Text("Số tiền cao nhất").tag(TransactionSortOrder.highestAmount)
          }
          Button("Xóa bộ lọc") { query = TransactionQuery() }
          if !demoEnabled, save != nil {
            NavigationLink("Quản lý danh mục") { CategoryManagementView() }
          }
        }
      }
      if !demoEnabled, save != nil {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Thêm", systemImage: "plus") { adding = true }
            .accessibilityIdentifier("addTransaction")
        }
      }
    }
    .sheet(isPresented: $adding) {
      if let save { TransactionEditorView(categories: categories, save: save) }
    }
  }
}

struct TransactionRow: View {
  let transaction: LedgerTransaction
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let layout =
      dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
    let income = transaction.kind == .income
    let amount = VND.formatted(income ? transaction.amount.amount : -transaction.amount.amount)

    layout {
      VStack(alignment: .leading, spacing: 4) {
        Text(transaction.title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
        Text(LedgerFormat.date(transaction.date, style: .dateTime.day().month().hour().minute()))
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Text(income ? "+\(amount)" : amount)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(income ? LedgerStyle.positive : LedgerStyle.cost)
        .monospacedDigit()
        .accessibilityLabel("\(transaction.kind.title), \(transaction.amount.formatted)")
    }
    .padding(.vertical, 3)
    .accessibilityElement(children: .combine)
  }
}

struct TransactionDetailView: View {
  let transaction: LedgerTransaction
  let demoEnabled: Bool
  var categories: [LedgerCategory] = []
  var categoryID: UUID? = nil
  var save: TransactionSaveAction? = nil
  var delete: TransactionDeleteAction? = nil
  @Environment(\.dismiss) private var dismiss
  @State private var edited: LedgerTransaction?
  @State private var editedCategoryID: UUID?
  @State private var editing = false
  @State private var confirmDelete = false
  @State private var deleting = false
  @State private var message: String?

  var body: some View {
    let transaction = edited ?? self.transaction
    let categoryID = edited == nil ? self.categoryID : editedCategoryID
    List {
      if demoEnabled {
        Section { DemoBanner() }
      }
      Section("Thông tin thu chi") {
        RecordDetailRow(title: "Nội dung", value: transaction.title)
        RecordDetailRow(title: "Loại", value: transaction.kind.title)
        RecordDetailRow(title: "Số tiền", value: transaction.amount.formatted)
        RecordDetailRow(
          title: "Danh mục",
          value: categories.first { $0.id == categoryID }?.name ?? "Chưa phân loại")
        RecordDetailRow(
          title: "Ngày ghi nhận",
          value: LedgerFormat.date(
            transaction.date, style: .dateTime.day().month().year().hour().minute())
        )
      }
    }
    .navigationTitle("Chi tiết thu chi")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if !demoEnabled, save != nil {
        Button("Sửa") { editing = true }.accessibilityIdentifier("editTransaction")
      }
    }
    .safeAreaInset(edge: .bottom) {
      if !demoEnabled, delete != nil {
        Button("Xóa thu chi", role: .destructive) { confirmDelete = true }
          .frame(maxWidth: .infinity, minHeight: LedgerStyle.minimumTouchHeight)
          .background(.regularMaterial)
          .disabled(deleting)
      }
    }
    .sheet(isPresented: $editing) {
      if let save {
        TransactionEditorView(
          transaction: transaction, categoryID: categoryID, categories: categories
        ) { updated, id in
          try await save(updated, id)
          edited = updated
          editedCategoryID = id
        }
      }
    }
    .confirmationDialog(
      "Xóa khoản thu chi này?", isPresented: $confirmDelete, titleVisibility: .visible
    ) {
      Button("Xóa thu chi", role: .destructive) {
        Task {
          deleting = true
          defer { deleting = false }
          do {
            try await delete?(transaction.id)
            dismiss()
          } catch { message = "Không thể xóa thu chi. Vui lòng thử lại." }
        }
      }
      .accessibilityIdentifier("confirmDeleteTransaction")
      Button("Hủy", role: .cancel) {}
    } message: {
      Text("Khoản thu chi sẽ bị xóa khỏi sổ và báo cáo.")
    }
    .ledgerError($message)
  }
}
