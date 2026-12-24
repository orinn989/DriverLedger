import Foundation

/// Human-readable export. This is not a restorable backup and never duplicates linked cash events.
public enum LedgerCSV {
  public static func export(snapshot: LedgerSnapshot, in interval: DateInterval) throws -> String {
    _ = try LedgerVehicleValidation(snapshot: snapshot)
    guard interval.duration > 0 else { throw LedgerError.invalidPeriod }
    var rows = [
      [
        "Loại bản ghi", "Mã", "Ngày (Việt Nam)", "Nội dung", "Trạng thái / Loại",
        "Giá cước / Số tiền (VND)", "Boa (VND)", "Hoa hồng (VND)", "Chi phí chuyến (VND)",
      ]
    ]
    for trip in snapshot.trips.sorted(by: { $0.startedAt < $1.startedAt })
    where includes(trip.accountingDate, in: interval) {
      rows.append([
        "Chuyến xe", trip.id.uuidString, date(trip.accountingDate),
        safeText("\(trip.start) → \(trip.destination)"), status(trip.status),
        trip.fare.formatted, trip.tip.formatted, trip.commission.formatted,
        trip.additionalExpense.formatted,
      ])
    }
    for transaction in snapshot.transactions.sorted(by: { $0.date < $1.date })
    where includes(transaction.date, in: interval) {
      rows.append([
        "Thu chi độc lập", transaction.id.uuidString, date(transaction.date),
        safeText(transaction.title), transaction.kind == .income ? "Thu" : "Chi",
        transaction.amount.formatted, "", "", "",
      ])
    }
    for payment in snapshot.payments.sorted(by: { $0.date < $1.date })
    where includes(payment.date, in: interval) {
      rows.append([
        "Thanh toán chuyến", payment.id.uuidString, date(payment.date), payment.tripID.uuidString,
        payment.kind == .payout ? "Nhận tiền chuyến" : "Trả hoa hồng", payment.amount.formatted, "",
        "", "",
      ])
    }
    return "\u{FEFF}" + rows.map { $0.map(quote).joined(separator: ",") }.joined(separator: "\r\n")
      + "\r\n"
  }

  private static func includes(_ date: Date, in interval: DateInterval) -> Bool {
    date >= interval.start && date < interval.end
  }

  private static func quote(_ value: String) -> String {
    "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
  }

  private static func safeText(_ value: String) -> String {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if let first = trimmed.first, "=+-@".contains(first) { return "'" + value }
    if value.first == "\t" || value.first == "\r" || value.first == "\n" { return "'" + value }
    return value
  }

  private static func date(_ value: Date) -> String {
    var style = Date.FormatStyle(date: .numeric, time: .shortened)
    style.locale = Locale(identifier: "vi_VN")
    style.calendar = LedgerCalendar.vietnam
    style.timeZone = LedgerCalendar.vietnam.timeZone
    return value.formatted(style)
  }

  private static func status(_ status: TripStatus) -> String {
    switch status {
    case .pending: "Chờ thực hiện"
    case .inProgress: "Đang thực hiện"
    case .completed: "Đã hoàn thành"
    case .cancelled: "Đã hủy"
    }
  }
}

public enum DeadlineReminderPlan {
  public static func fireDate(
    for deadline: VehicleDeadline, now: Date,
    daysBefore: Int = 7, calendar: Calendar = LedgerCalendar.vietnam
  ) -> Date? {
    guard !deadline.isCompleted, daysBefore >= 0, daysBefore <= 365,
      deadline.daysRemaining(asOf: now, calendar: calendar) != nil,
      let day = calendar.date(byAdding: .day, value: -daysBefore, to: deadline.dueDate),
      let candidate = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)
    else { return nil }
    if candidate > now { return candidate }
    guard
      let end = calendar.date(
        byAdding: .day, value: 1, to: calendar.startOfDay(for: deadline.dueDate)), end > now
    else { return nil }
    let soon = now.addingTimeInterval(60)
    return soon < end ? soon : nil
  }
}
