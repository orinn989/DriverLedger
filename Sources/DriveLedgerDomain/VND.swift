import Foundation

public enum LedgerError: Error, Equatable, Sendable {
  case negativeAmount
  case amountOverflow
  case invalidDistance
  case duplicateTrip(UUID)
  case duplicateTransaction(UUID)
  case invalidPeriod
}

/// A nonnegative ledger line item stored in whole Vietnamese dong.
public struct VND: Equatable, Sendable {
  public let amount: Int64

  public init(_ amount: Int64) throws {
    guard amount >= 0 else { throw LedgerError.negativeAmount }
    self.amount = amount
  }

  private init(validatedAmount: Int64) {
    amount = validatedAmount
  }

  public static let zero = Self(validatedAmount: 0)

  public static func formatted(_ amount: Int64) -> String {
    amount.formatted(.currency(code: "VND").locale(Locale(identifier: "vi_VN")))
  }

  public var formatted: String { Self.formatted(amount) }
}
