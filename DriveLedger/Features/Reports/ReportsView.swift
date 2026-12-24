import DriveLedgerDomain
import SwiftUI

private enum ReportSelection: Hashable {
  case preset(ReportPeriod)
  case custom
}

struct ReportsView: View {
  let presentation: LedgerPresentation
  let demoEnabled: Bool
  @State private var selection = ReportSelection.preset(.lastSevenDays)
  @State private var start: Date
  @State private var end: Date

  init(presentation: LedgerPresentation, demoEnabled: Bool) {
    self.presentation = presentation
    self.demoEnabled = demoEnabled
    _start = State(
      initialValue: LedgerCalendar.vietnam.dateInterval(of: .month, for: presentation.asOf)?.start
        ?? presentation.asOf)
    _end = State(initialValue: presentation.asOf)
  }

  var body: some View {
    let selected = try? selectedReport()
    LedgerContent(demoEnabled: demoEnabled) {
      if presentation.snapshot.isEmpty {
        LedgerEmptyState(
          title: "Chưa có báo cáo", icon: "chart.bar.xaxis",
          description: "Báo cáo được tổng hợp từ chuyến đã hoàn thành và các khoản thu chi."
        )
      } else {
        LedgerCard {
          VStack(alignment: .leading, spacing: 12) {
            Picker("Kỳ báo cáo", selection: $selection) {
              ForEach(ReportPeriod.allCases) { period in
                Text(period.title).tag(ReportSelection.preset(period))
              }
              Text("Tùy chọn ngày").tag(ReportSelection.custom)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("reportPeriod")
            if selection == .custom {
              DatePicker("Từ ngày", selection: $start, displayedComponents: .date)
              DatePicker("Đến hết ngày", selection: $end, displayedComponents: .date)
              Text("Tối đa 3.660 ngày; ngày kết thúc được tính trọn ngày theo giờ Việt Nam.")
                .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
            }
            if let bundle = selected {
              RecordDetailRow(
                title: "Lợi nhuận vận hành", value: VND.formatted(bundle.report.summary.profit)
              )
              .accessibilityIdentifier("reportProfit")
            }
          }
        }
        if let bundle = selected {
          RevenueChart(report: bundle.report, title: "Doanh thu và chi phí")
          FinancialSummaryGrid(summary: bundle.report.summary)
          CashSummaryCard(summary: bundle.cash)
          analytics(in: bundle.interval, profit: bundle.report.summary.profit)
        } else {
          LedgerEmptyState(
            title: "Khoảng ngày chưa hợp lệ", icon: "calendar.badge.exclamationmark",
            description: "Ngày kết thúc phải từ ngày bắt đầu trở đi, trong phạm vi 3.660 ngày.")
        }
        Text("Lợi nhuận vận hành chưa bao gồm khấu hao xe và chi phí định kỳ chưa cấu hình.")
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
      }
    }
  }

  private func selectedReport() throws -> (
    interval: DateInterval, report: LedgerReport, cash: CashSummary
  ) {
    switch selection {
    case .preset(let period):
      return (
        try period.interval(containing: presentation.asOf, calendar: LedgerCalendar.vietnam),
        presentation.report(for: period), presentation.cash(for: period)
      )
    case .custom:
      let interval = try ReportDateRange(start: start, endInclusive: end).interval
      return (interval, try presentation.report(in: interval), try presentation.cash(in: interval))
    }
  }

  @ViewBuilder
  private func analytics(in interval: DateInterval, profit: Int64) -> some View {
    if case .preset(let period) = selection,
      let previous = try? presentation.previousReport(for: period)
    {
      LedgerCard {
        VStack(alignment: .leading, spacing: 10) {
          Text("So với kỳ trước").font(.headline).accessibilityAddTraits(.isHeader)
          RecordDetailRow(
            title: "Lợi nhuận kỳ trước", value: VND.formatted(previous.summary.profit))
          RecordDetailRow(
            title: "Thay đổi lợi nhuận",
            value:
              LedgerAnalytics.profitChange(current: profit, previous: previous.summary.profit).map(
                VND.formatted) ?? "Vượt giới hạn so sánh")
          Text("So sánh với toàn bộ kỳ lịch liền trước.").font(.footnote).foregroundStyle(
            .secondary)
        }
      }
    }
    if let analytics = try? LedgerAnalytics(snapshot: presentation.snapshot),
      let platforms = try? analytics.platforms(in: interval),
      let categories = try? analytics.categories(in: interval)
    {
      LedgerCard {
        VStack(alignment: .leading, spacing: 12) {
          Text("Doanh thu chuyến theo nền tảng").font(.headline).accessibilityAddTraits(.isHeader)
          if platforms.isEmpty {
            Text("Chưa có chuyến hoàn thành trong kỳ.").foregroundStyle(LedgerStyle.secondaryText)
          }
          ForEach(platforms) { platform in
            RecordDetailRow(
              title: "\(platform.id.title) · \(platform.summary.completedTrips) chuyến",
              value: VND.formatted(platform.summary.grossRevenue))
          }
          Text(
            "Gồm giá cước và boa của chuyến hoàn thành; khoản thu độc lập nằm trong danh mục bên dưới."
          )
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
        }
      }
      LedgerCard {
        VStack(alignment: .leading, spacing: 12) {
          Text("Thu chi độc lập theo danh mục").font(.headline).accessibilityAddTraits(.isHeader)
          if categories.isEmpty {
            Text("Chưa có khoản thu chi trong kỳ.").foregroundStyle(LedgerStyle.secondaryText)
          }
          ForEach(categories) { total in
            let name =
              presentation.snapshot.categories.first { $0.id == total.categoryID }?.name
              ?? "Chưa phân loại"
            RecordDetailRow(
              title: "\(name) · \(total.kind.title)", value: VND.formatted(total.amount))
          }
        }
      }
    }
  }
}
