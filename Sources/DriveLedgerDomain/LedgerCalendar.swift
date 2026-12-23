import Foundation

public enum LedgerCalendar {
  public static var vietnam: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "vi_VN")
    calendar.timeZone =
      TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? TimeZone(secondsFromGMT: 25_200) ?? .gmt
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 4
    return calendar
  }
}

public enum ReportPeriod: CaseIterable, Identifiable, Sendable {
  case today, lastSevenDays, thisMonth

  public var id: Self { self }

  public func interval(containing date: Date, calendar: Calendar) throws -> DateInterval {
    let interval: DateInterval?
    switch self {
    case .today:
      interval = calendar.dateInterval(of: .day, for: date)
    case .lastSevenDays:
      let today = calendar.startOfDay(for: date)
      if let start = calendar.date(byAdding: .day, value: -6, to: today),
        let end = calendar.date(byAdding: .day, value: 1, to: today)
      {
        interval = DateInterval(start: start, end: end)
      } else {
        interval = nil
      }
    case .thisMonth:
      interval = calendar.dateInterval(of: .month, for: date)
    }
    guard let interval, interval.duration > 0 else { throw LedgerError.invalidPeriod }
    return interval
  }
}
