import DriveLedgerDomain
import Foundation
import XCTest

final class VNDTests: XCTestCase {
  func testLineItemsRejectNegativeAmountsAndAcceptZero() throws {
    XCTAssertThrowsError(try VND(-1)) { XCTAssertEqual($0 as? LedgerError, .negativeAmount) }
    XCTAssertEqual(try VND(0), .zero)
  }

  func testVietnameseCurrencyUsesGroupingWithoutFractionDigits() throws {
    let amount = try VND(150_000)
    XCTAssertEqual(withoutWhitespace(amount.formatted), "150.000₫")
    XCTAssertEqual(withoutWhitespace(VND.zero.formatted), "0₫")
  }

  func testFormattingPreservesEveryDigitAndNegativeProfitSign() {
    XCTAssertEqual(withoutWhitespace(VND.formatted(Int64.max)), "9.223.372.036.854.775.807₫")
    XCTAssertEqual(withoutWhitespace(VND.formatted(-123)), "-123₫")
  }

  private func withoutWhitespace(_ text: String) -> String {
    text.filter { !$0.isWhitespace }
  }
}
