import Foundation

public struct TransactionDraft: Equatable, Sendable {
  public var id: UUID
  public var title: String
  public var kind: TransactionKind
  public var amount: String
  public var date: Date
  public var categoryID: UUID?

  public init(transaction: LedgerTransaction? = nil, categoryID: UUID? = nil, now: Date = Date()) {
    id = transaction?.id ?? UUID()
    title = transaction?.title ?? ""
    kind = transaction?.kind ?? .expense
    amount = String(transaction?.amount.amount ?? 0)
    date = transaction?.date ?? now
    self.categoryID = categoryID
  }

  public func makeTransaction() throws -> LedgerTransaction {
    let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else { throw LedgerInputError.requiredTitle }
    guard date.timeIntervalSince1970.isFinite, date >= .distantPast, date <= .distantFuture else {
      throw LedgerInputError.invalidDate
    }
    return LedgerTransaction(
      id: id, title: title, kind: kind, amount: try VND.parseInput(amount), date: date)
  }
}

public enum TransactionSortOrder: String, CaseIterable, Sendable {
  case newest, oldest, highestAmount
}

public struct TransactionQuery: Sendable {
  public var text = ""
  public var kind: TransactionKind?
  public var categoryID: UUID?
  public var order: TransactionSortOrder = .newest

  public init() {}

  public func apply(
    to transactions: [LedgerTransaction], assignments: [TransactionCategoryAssignment]
  ) -> [LedgerTransaction] {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let assigned = Set(assignments.filter { $0.categoryID == categoryID }.map(\.transactionID))
    return transactions.filter { transaction in
      (kind == nil || transaction.kind == kind)
        && (categoryID == nil || assigned.contains(transaction.id))
        && (text.isEmpty
          || transaction.title.range(
            of: text,
            options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "vi_VN"))
            != nil)
    }.sorted { lhs, rhs in
      switch order {
      case .newest: if lhs.date != rhs.date { return lhs.date > rhs.date }
      case .oldest: if lhs.date != rhs.date { return lhs.date < rhs.date }
      case .highestAmount:
        if lhs.amount != rhs.amount { return lhs.amount.amount > rhs.amount.amount }
      }
      return lhs.id.uuidString < rhs.id.uuidString
    }
  }
}
