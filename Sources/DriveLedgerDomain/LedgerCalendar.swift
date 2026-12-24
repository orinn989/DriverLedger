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

public enum ReportPeriod: CaseIterable, Identifiable, Hashable, Sendable {
  case today, yesterday, lastSevenDays, thisWeek, thisMonth, lastMonth, thisYear

  public var id: Self { self }

  public func interval(containing date: Date, calendar: Calendar) throws -> DateInterval {
    let interval: DateInterval?
    switch self {
    case .today:
      interval = calendar.dateInterval(of: .day, for: date)
    case .yesterday:
      interval = calendar.date(byAdding: .day, value: -1, to: date).flatMap {
        calendar.dateInterval(of: .day, for: $0)
      }
    case .thisWeek:
      interval = calendar.dateInterval(of: .weekOfYear, for: date)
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
    case .lastMonth:
      interval = calendar.date(byAdding: .month, value: -1, to: date).flatMap {
        calendar.dateInterval(of: .month, for: $0)
      }
    case .thisYear:
      interval = calendar.dateInterval(of: .year, for: date)
    }
    guard let interval, interval.duration > 0 else { throw LedgerError.invalidPeriod }
    return interval
  }

  public func previousInterval(containing date: Date, calendar: Calendar) throws -> DateInterval {
    let current = try interval(containing: date, calendar: calendar)
    let component: Calendar.Component
    let value: Int
    switch self {
    case .today, .yesterday:
      component = .day
      value = -1
    case .lastSevenDays:
      component = .day
      value = -7
    case .thisWeek:
      component = .weekOfYear
      value = -1
    case .thisMonth, .lastMonth:
      component = .month
      value = -1
    case .thisYear:
      component = .year
      value = -1
    }
    guard let start = calendar.date(byAdding: component, value: value, to: current.start) else {
      throw LedgerError.invalidPeriod
    }
    return DateInterval(start: start, end: current.start)
  }
}

public struct ReportDateRange: Equatable, Sendable {
  public let interval: DateInterval

  public init(start: Date, endInclusive: Date, calendar: Calendar = LedgerCalendar.vietnam) throws {
    guard start.timeIntervalSince1970.isFinite, endInclusive.timeIntervalSince1970.isFinite,
      start >= .distantPast, endInclusive <= .distantFuture
    else { throw LedgerError.invalidPeriod }
    let first = calendar.startOfDay(for: start)
    let last = calendar.startOfDay(for: endInclusive)
    guard last >= first, let end = calendar.date(byAdding: .day, value: 1, to: last),
      let days = calendar.dateComponents([.day], from: first, to: end).day,
      days > 0, days <= 3_660
    else { throw LedgerError.invalidPeriod }
    interval = DateInterval(start: first, end: end)
  }
}
