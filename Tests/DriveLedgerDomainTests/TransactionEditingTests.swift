import Foundation
import XCTest

@testable import DriveLedgerDomain

final class TransactionEditingTests: XCTestCase {
  func testTransactionDraftTrimsInputAndRejectsEmptyTitleAndInvalidDate() throws {
    var draft = TransactionDraft(now: Date(timeIntervalSince1970: 1_800_000_000))
    draft.title = "  Đổ xăng  "
    draft.amount = "100.000"
    let transaction = try draft.makeTransaction()
    XCTAssertEqual(transaction.id, draft.id)
    XCTAssertEqual(transaction.title, "Đổ xăng")
    XCTAssertEqual(transaction.amount.amount, 100_000)
    XCTAssertEqual(try TransactionDraft(transaction: transaction).makeTransaction(), transaction)
    draft.title = " "
    XCTAssertThrowsError(try draft.makeTransaction())
    draft.title = "Xăng"
    draft.date = Date(timeIntervalSince1970: .infinity)
    XCTAssertThrowsError(try draft.makeTransaction())
  }

  func testTransactionQueryCombinesKindCategorySearchAndAmountOrder() throws {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let fuel = LedgerTransaction(
      id: UUID(), title: "Nhiên liệu", kind: .expense, amount: try VND(100), date: date)
    let bonus = LedgerTransaction(
      id: UUID(), title: "Thưởng", kind: .income, amount: try VND(200), date: date)
    let category = LedgerCategory(name: "Xăng", kind: .expense)
    let assignments = [
      TransactionCategoryAssignment(transactionID: fuel.id, categoryID: category.id)
    ]
    var query = TransactionQuery()
    query.text = "nhien lieu"
    query.kind = .expense
    query.categoryID = category.id
    XCTAssertEqual(query.apply(to: [fuel, bonus], assignments: assignments), [fuel])
    query.kind = .income
    XCTAssertTrue(query.apply(to: [fuel, bonus], assignments: assignments).isEmpty)
    query = TransactionQuery()
    query.order = .highestAmount
    XCTAssertEqual(query.apply(to: [fuel, bonus], assignments: assignments), [bonus, fuel])
  }
}
