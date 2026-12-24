import DriveLedgerDomain
import Foundation

extension VehicleDeadlineKind {
  var title: String {
    switch self {
    case .registration: "Đăng ký xe"
    case .insurance: "Bảo hiểm"
    case .inspection: "Đăng kiểm"
    case .maintenance: "Bảo dưỡng"
    case .other: "Khác"
    }
  }
}

extension CommissionSettlementMode {
  var title: String { self == .withheld ? "Khấu trừ từ tiền nhận" : "Trả hoa hồng riêng" }
}

extension TripPaymentKind {
  var title: String { self == .payout ? "Nhận tiền chuyến" : "Trả hoa hồng" }
}

extension TripPlatform {
  var title: String {
    switch self {
    case .independent: "Taxi độc lập"
    case .grab: "Grab"
    case .be: "Be"
    case .xanhSM: "Xanh SM"
    case .other: "Nền tảng khác"
    }
  }
}

extension TripStatus {
  var title: String {
    switch self {
    case .pending: "Đang chờ"
    case .inProgress: "Đang chạy"
    case .completed: "Hoàn thành"
    case .cancelled: "Đã hủy"
    }
  }
}

extension TransactionKind {
  var title: String { self == .income ? "Khoản thu" : "Khoản chi" }
}

extension ReportPeriod {
  var title: String {
    switch self {
    case .today: "Hôm nay"
    case .yesterday: "Hôm qua"
    case .lastSevenDays: "7 ngày qua"
    case .thisMonth: "Tháng này"
    case .thisWeek: "Tuần này"
    case .lastMonth: "Tháng trước"
    case .thisYear: "Năm nay"
    }
  }
}

enum LedgerFormat {
  static let locale = Locale(identifier: "vi_VN")

  static func date(_ date: Date, style: Date.FormatStyle) -> String {
    var style = style
    style.locale = locale
    style.calendar = LedgerCalendar.vietnam
    style.timeZone = LedgerCalendar.vietnam.timeZone
    return date.formatted(style)
  }

  static func distance(_ value: Double) -> String {
    let amount = value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    return "\(amount) km"
  }
}
