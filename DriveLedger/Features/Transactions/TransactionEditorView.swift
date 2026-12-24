import DriveLedgerDomain
import SwiftUI

typealias TransactionSaveAction = @MainActor (LedgerTransaction, UUID?) async throws -> Void
typealias TransactionDeleteAction = @MainActor (UUID) async throws -> Void
struct TransactionEditorView: View {
  let categories: [LedgerCategory]
  let save: TransactionSaveAction
  private let original: TransactionDraft
  private let isNew: Bool
  @Environment(\.dismiss) private var dismiss
  @State private var draft: TransactionDraft
  @State private var saving = false
  @State private var discard = false
  @State private var message: String?

  init(
    transaction: LedgerTransaction? = nil, categoryID: UUID? = nil,
    categories: [LedgerCategory], save: @escaping TransactionSaveAction
  ) {
    let draft = TransactionDraft(transaction: transaction, categoryID: categoryID)
    original = draft
    isNew = transaction == nil
    _draft = State(initialValue: draft)
    self.categories = categories
    self.save = save
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Khoản thu chi độc lập") {
          TextField("Nội dung", text: $draft.title)
            .autocorrectionDisabled()
            .accessibilityIdentifier("transactionTitle")
          Picker("Loại", selection: $draft.kind) {
            ForEach(TransactionKind.allCases, id: \.self) { Text($0.title).tag($0) }
          }
          LabeledContent("Số tiền (VND)") {
            TextField("0", text: $draft.amount)
              .keyboardType(.numberPad)
              .multilineTextAlignment(.trailing)
              .accessibilityLabel("Số tiền")
              .accessibilityIdentifier("transactionAmount")
          }
          DatePicker("Ngày ghi nhận", selection: $draft.date)
          Picker("Danh mục", selection: $draft.categoryID) {
            Text("Chưa phân loại").tag(Optional<UUID>.none)
            ForEach(categories.filter { $0.kind == draft.kind }) { category in
              Text(category.name).tag(Optional(category.id))
            }
          }
        }
        Section {
          Text(
            "Chỉ ghi khoản thu chi độc lập đã phát sinh. Tiền nhận chuyến và hoa hồng được ghi tại phần Thanh toán của chuyến xe để tránh tính trùng."
          )
          .font(.footnote)
          .foregroundStyle(LedgerStyle.secondaryText)
        }
      }
      .disabled(saving)
      .navigationTitle(isNew ? "Thêm thu chi" : "Sửa thu chi")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Hủy") {
            if draft == original { dismiss() } else { discard = true }
          }.disabled(saving)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Lưu") {
            Task {
              saving = true
              defer { saving = false }
              do {
                try await save(draft.makeTransaction(), draft.categoryID)
                dismiss()
              } catch { message = LedgerErrorMessage.text(for: error) }
            }
          }
          .disabled(saving)
          .accessibilityIdentifier("saveTransaction")
        }
      }
      .onChange(of: draft.kind) { _, _ in draft.categoryID = nil }
      .interactiveDismissDisabled(draft != original || saving)
      .confirmationDialog(
        "Bỏ các thay đổi chưa lưu?", isPresented: $discard, titleVisibility: .visible
      ) {
        Button("Bỏ thay đổi", role: .destructive) { dismiss() }
        Button("Tiếp tục sửa", role: .cancel) {}
      }
      .ledgerError($message, title: "Chưa thể lưu thu chi")
    }.ledgerPrivacyProtection()
      .environment(\.locale, LedgerFormat.locale)
      .environment(\.calendar, LedgerCalendar.vietnam)
      .environment(\.timeZone, LedgerCalendar.vietnam.timeZone)
  }
}
