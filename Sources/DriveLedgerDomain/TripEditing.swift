import Foundation

public enum LedgerInputError: Error, Equatable, Sendable {
  case requiredRoute
  case invalidAmount
  case invalidDates
  case invalidDistance
  case readOnly
  case requiredTitle
  case invalidDate
  case storeUnavailable
}

extension VND {
  /// Whole VND, with optional Vietnamese thousands separators. Fractions are rejected.
  public static func parseInput(_ input: String) throws -> Self {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let groups = text.split(separator: ".", omittingEmptySubsequences: false)
    if groups.count > 1 {
      guard let first = groups.first, (1...3).contains(first.count),
        groups.dropFirst().allSatisfy({ $0.count == 3 })
      else { throw LedgerInputError.invalidAmount }
    }
    let digits = groups.joined()
    guard !digits.isEmpty, digits.utf8.allSatisfy({ (48...57).contains($0) }) else {
      throw LedgerInputError.invalidAmount
    }
    guard let amount = Int64(digits) else { throw LedgerError.amountOverflow }
    return try VND(amount)
  }
}

public struct TripDraft: Equatable, Sendable {
  public var id: UUID
  public var start: String
  public var destination: String
  public var startedAt: Date
  public var endedAt: Date
  public var platform: TripPlatform
  public var status: TripStatus
  public var fare: String
  public var commission: String
  public var additionalExpense: String
  public var tip: String
  public var distance: String

  public init(trip: Trip? = nil, now: Date = Date()) {
    id = trip?.id ?? UUID()
    start = trip?.start ?? ""
    destination = trip?.destination ?? ""
    startedAt = trip?.startedAt ?? now
    endedAt = trip?.endedAt ?? now
    platform = trip?.platform ?? .independent
    status = trip?.status ?? .completed
    fare = String(trip?.fare.amount ?? 0)
    commission = String(trip?.commission.amount ?? 0)
    additionalExpense = String(trip?.additionalExpense.amount ?? 0)
    tip = String(trip?.tip.amount ?? 0)
    distance =
      trip?.distanceKilometers.map { String($0).replacingOccurrences(of: ".", with: ",") } ?? ""
  }

  public func makeTrip() throws -> Trip {
    let start = start.trimmingCharacters(in: .whitespacesAndNewlines)
    let destination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !start.isEmpty, !destination.isEmpty else { throw LedgerInputError.requiredRoute }
    guard startedAt.timeIntervalSince1970.isFinite,
      endedAt.timeIntervalSince1970.isFinite,
      startedAt >= .distantPast, startedAt <= .distantFuture,
      endedAt >= .distantPast, endedAt <= .distantFuture,
      status != .completed || endedAt >= startedAt
    else { throw LedgerInputError.invalidDates }
    let distanceText = distance.trimmingCharacters(in: .whitespacesAndNewlines)
    let kilometers: Double?
    if distanceText.isEmpty {
      kilometers = nil
    } else {
      guard let value = Double(distanceText.replacingOccurrences(of: ",", with: ".")),
        value.isFinite, value >= 0
      else { throw LedgerInputError.invalidDistance }
      kilometers = value
    }
    let fare = try VND.parseInput(fare)
    let tip = try VND.parseInput(tip)
    let commission = try VND.parseInput(commission)
    let expense = try VND.parseInput(additionalExpense)
    guard !fare.amount.addingReportingOverflow(tip.amount).overflow,
      !commission.amount.addingReportingOverflow(expense.amount).overflow
    else { throw LedgerError.amountOverflow }
    return Trip(
      id: id, start: start, destination: destination, startedAt: startedAt,
      endedAt: status == .completed ? endedAt : nil, platform: platform, status: status,
      fare: fare, commission: commission, additionalExpense: expense, tip: tip,
      distanceKilometers: kilometers)
  }
}

public enum TripSortOrder: String, CaseIterable, Sendable {
  case newest, oldest, highestFare
}

public struct TripQuery: Sendable {
  public var text = ""
  public var status: TripStatus?
  public var platform: TripPlatform?
  public var order: TripSortOrder = .newest

  public init() {}

  public func apply(to trips: [Trip]) -> [Trip] {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trips.filter { trip in
      (status == nil || trip.status == status)
        && (platform == nil || trip.platform == platform)
        && (text.isEmpty
          || "\(trip.start) \(trip.destination)".range(
            of: text, options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "vi_VN")) != nil)
    }.sorted { lhs, rhs in
      switch order {
      case .newest:
        if lhs.startedAt != rhs.startedAt { return lhs.startedAt > rhs.startedAt }
      case .oldest:
        if lhs.startedAt != rhs.startedAt { return lhs.startedAt < rhs.startedAt }
      case .highestFare:
        if lhs.fare != rhs.fare { return lhs.fare.amount > rhs.fare.amount }
      }
      return lhs.id.uuidString < rhs.id.uuidString
    }
  }
}
