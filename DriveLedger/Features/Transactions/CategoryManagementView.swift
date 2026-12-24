import DriveLedgerDomain
import SwiftUI

struct CategoryManagementView: View {
  @Environment(LedgerViewModel.self) private var ledger
  @State private var adding = false
  @State private var editing: LedgerCategory?
  @State private var deleting: LedgerCategory?
  @State private var message: String?

  var body: some View {
    List {
      let categories = ledger.presentation?.snapshot.categories ?? []
      if categories.isEmpty {
        LedgerEmptyState(
          title: "Chưa có danh mục", icon: "tag",
          description: "Thêm danh mục để phân loại các khoản thu chi.")
      }
      ForEach(TransactionKind.allCases, id: \.self) { kind in
        Section(kind.title) {
          ForEach(categories.filter { $0.kind == kind }.sorted { $0.name < $1.name }) { category in
            Button(category.name) { editing = category }
              .foregroundStyle(.primary)
              .swipeActions {
                Button("Xóa", role: .destructive) { deleting = category }
              }
          }
        }
      }
    }
    .navigationTitle("Danh mục thu chi")
    .toolbar { Button("Thêm", systemImage: "plus") { adding = true } }
    .sheet(isPresented: $adding) { CategoryEditorView { try await ledger.save(category: $0) } }
    .sheet(item: $editing) { category in
      CategoryEditorView(category: category) { try await ledger.save(category: $0) }
    }
    .confirmationDialog(
      "Xóa danh mục này?",
      isPresented: Binding(
        get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible
    ) {
      Button("Xóa danh mục", role: .destructive) {
        if let deleting {
          Task {
            do { try await ledger.deleteCategory(id: deleting.id) } catch {
              message = LedgerErrorMessage.text(for: error)
            }
            self.deleting = nil
          }
        }
      }
      Button("Hủy", role: .cancel) { deleting = nil }
    } message: {
      Text("Các khoản thu chi được giữ lại và chuyển về Chưa phân loại.")
    }
    .ledgerError($message)
  }
}
private struct CategoryEditorView: View {
  let category: LedgerCategory?
  let save: @MainActor (LedgerCategory) async throws -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var name: String
  @State private var id: UUID
  @State private var kind: TransactionKind
  @State private var saving = false
  @State private var message: String?

  init(
    category: LedgerCategory? = nil,
    save: @escaping @MainActor (LedgerCategory) async throws -> Void
  ) {
    self.category = category
    _id = State(initialValue: category?.id ?? UUID())
    self.save = save
    _name = State(initialValue: category?.name ?? "")
    _kind = State(initialValue: category?.kind ?? .expense)
  }

  var body: some View {
    NavigationStack {
      Form {
        TextField("Tên danh mục", text: $name)
          .accessibilityIdentifier("categoryName")
        Picker("Loại", selection: $kind) {
          ForEach(TransactionKind.allCases, id: \.self) { Text($0.title).tag($0) }
        }
      }
      .disabled(saving)
      .navigationTitle(category == nil ? "Thêm danh mục" : "Sửa danh mục")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() }.disabled(saving) }
        ToolbarItem(placement: .confirmationAction) {
          Button("Lưu") {
            Task {
              saving = true
              defer { saving = false }
              do {
                try await save(.init(id: id, name: name, kind: kind))
                dismiss()
              } catch { message = LedgerErrorMessage.text(for: error) }
            }
          }.disabled(saving)
        }
      }
      .interactiveDismissDisabled(
        saving || name != (category?.name ?? "") || kind != (category?.kind ?? .expense)
      )
      .ledgerError($message)
    }.ledgerPrivacyProtection()
  }
}
