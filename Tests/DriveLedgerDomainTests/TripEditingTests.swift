import Foundation
import XCTest

@testable import DriveLedgerDomain

final class TripEditingTests: XCTestCase {
  private func draft() -> TripDraft {
    var draft = TripDraft(now: Date(timeIntervalSince1970: 1_800_000_000))
    draft.start = "  Tân Bình  "
    draft.destination = "Quận 1"
    draft.fare = "150.000"
    draft.commission = "30000"
    draft.distance = "12,5"
    return draft
  }

  func testVietnameseWholeDongParsingRejectsFractionalAndMalformedAmounts() throws {
    for text in ["150000", "150.000", " 150.000\n"] {
      XCTAssertEqual(try VND.parseInput(text).amount, 150_000)
    }
    XCTAssertEqual(try VND.parseInput("0"), .zero)
    for text in ["-1", "1,5", "12.34", "1..000", "abc", "", "1e6"] {
      XCTAssertThrowsError(try VND.parseInput(text))
    }
    XCTAssertThrowsError(try VND.parseInput("9223372036854775808")) {
      XCTAssertEqual($0 as? LedgerError, .amountOverflow)
    }
  }

  func testDraftTrimsRouteAndPreservesIdentityAndOptionalDistance() throws {
    let input = draft()
    let trip = try input.makeTrip()
    XCTAssertEqual(trip.id, input.id)
    XCTAssertEqual(trip.start, "Tân Bình")
    XCTAssertEqual(trip.distanceKilometers, 12.5)
    XCTAssertEqual(try TripDraft(trip: trip).makeTrip(), trip)
    var withoutDistance = input
    withoutDistance.distance = ""
    XCTAssertNil(try withoutDistance.makeTrip().distanceKilometers)
    withoutDistance.distance = "0"
    XCTAssertEqual(try withoutDistance.makeTrip().distanceKilometers, 0)
  }

  func testDraftRejectsMissingRouteInvalidDatesAndNonFiniteDistance() {
    var input = draft()
    input.start = " "
    XCTAssertThrowsError(try input.makeTrip())
    input = draft()
    input.endedAt = input.startedAt.addingTimeInterval(-1)
    XCTAssertThrowsError(try input.makeTrip())
    input.status = .cancelled
    XCTAssertNil(try input.makeTrip().endedAt)
    for distance in ["-1", "nan", "inf", "1,2,3"] {
      input.distance = distance
      XCTAssertThrowsError(try input.makeTrip())
    }
  }

  func testDraftRejectsPerTripAmountOverflow() {
    var input = draft()
    input.fare = String(Int64.max)
    input.tip = "1"
    XCTAssertThrowsError(try input.makeTrip()) {
      XCTAssertEqual($0 as? LedgerError, .amountOverflow)
    }
  }

  func testQueryCombinesVietnameseSearchStatusPlatformAndDeterministicSorting() throws {
    let completed = try draft().makeTrip()
    var second = draft()
    second.id = UUID()
    second.status = .cancelled
    second.platform = .grab
    second.fare = "200000"
    second.startedAt = second.startedAt.addingTimeInterval(10)
    let cancelled = try second.makeTrip()
    var query = TripQuery()
    query.text = "tan binh"
    XCTAssertEqual(query.apply(to: [completed, cancelled]), [cancelled, completed])
    query.status = .completed
    XCTAssertEqual(query.apply(to: [completed, cancelled]), [completed])
    query.platform = .grab
    XCTAssertTrue(query.apply(to: [completed, cancelled]).isEmpty)
    query = TripQuery()
    query.order = .oldest
    XCTAssertEqual(query.apply(to: [cancelled, completed]), [completed, cancelled])
    query.order = .highestFare
    XCTAssertEqual(query.apply(to: [completed, cancelled]), [cancelled, completed])
  }
}
