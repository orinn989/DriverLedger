import DriveLedgerDomain
import Foundation

struct DemoLedgerRepository: LedgerRepository {
  let asOf: Date

  func load() async throws -> LedgerSnapshot {
    try loadSnapshot()
  }

  func loadSnapshot() throws -> LedgerSnapshot {
    let calendar = LedgerCalendar.vietnam
    let today = calendar.startOfDay(for: asOf)
    let dailyFares: [Int64] = [280_000, 440_000, 335_000, 570_000, 460_000, 610_000, 525_000]
    let dailyCosts: [Int64] = [70_000, 125_000, 85_000, 165_000, 100_000, 180_000, 95_000]

    var trips: [Trip] = []
    var transactions: [LedgerTransaction] = []
    let platforms: [TripPlatform] = [.grab, .be, .xanhSM]
    for index in dailyFares.indices {
      let serviceDay = try day(index - 6, from: today, calendar: calendar)
      let platform = platforms[index % platforms.count]
      trips.append(
        try trip(
          id: UInt8(index), on: serviceDay, hour: 8,
          start: "Tân Bình", destination: "Quận 1", platform: platform,
          fare: dailyFares[index], commission: dailyFares[index] / 5, distance: 19.5
        )
      )
      transactions.append(
        LedgerTransaction(
          id: id(UInt8(index + 32)), title: index.isMultiple(of: 2) ? "Nhiên liệu" : "Sạc điện",
          kind: .expense, amount: try VND(dailyCosts[index]),
          date: serviceDay.addingTimeInterval(39_600)
        )
      )
    }

    trips.append(
      try trip(
        id: 8, on: today, hour: 11, start: "Bình Thạnh", destination: "Thủ Đức",
        platform: .grab, fare: 185_000, commission: 37_000, tip: 15_000, distance: 13.4
      )
    )
    trips.append(
      try trip(
        id: 9, on: today, hour: 15, start: "Quận 3", destination: "Tân Phú",
        platform: .independent, fare: 230_000, commission: 0, distance: 15.2
      )
    )
    trips.append(
      try trip(
        id: 10, on: today, hour: 16, start: "Phú Nhuận", destination: "Quận 5",
        platform: .be, fare: 130_000, commission: 26_000, distance: nil, status: .cancelled
      )
    )
    transactions.append(
      LedgerTransaction(
        id: id(41), title: "Thưởng nền tảng", kind: .income,
        amount: try VND(45_000), date: today.addingTimeInterval(46_800)
      )
    )
    transactions.append(
      LedgerTransaction(
        id: id(42), title: "Phí gửi xe", kind: .expense,
        amount: try VND(30_000), date: today.addingTimeInterval(54_000)
      )
    )
    return LedgerSnapshot(trips: trips, transactions: transactions)
  }

  private func trip(
    id identifier: UInt8, on day: Date, hour: Int, start: String, destination: String,
    platform: TripPlatform, fare: Int64, commission: Int64, tip: Int64 = 0,
    distance: Double?, status: TripStatus = .completed
  ) throws -> Trip {
    let startedAt = day.addingTimeInterval(TimeInterval(hour * 3_600))
    return Trip(
      id: id(identifier), start: start, destination: destination, startedAt: startedAt,
      endedAt: status == .completed ? startedAt.addingTimeInterval(2_100) : nil,
      platform: platform, status: status, fare: try VND(fare), commission: try VND(commission),
      additionalExpense: .zero, tip: try VND(tip), distanceKilometers: distance
    )
  }

  private func day(_ offset: Int, from date: Date, calendar: Calendar) throws -> Date {
    guard let date = calendar.date(byAdding: .day, value: offset, to: date) else {
      throw LedgerError.invalidPeriod
    }
    return date
  }

  private func id(_ value: UInt8) -> UUID {
    UUID(uuid: (0xDE, 0x4D, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, value))
  }
}
