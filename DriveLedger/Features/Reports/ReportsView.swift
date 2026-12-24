import DriveLedgerDomain
import SwiftUI

struct ReportsView: View {
  let presentation: LedgerPresentation
  let demoEnabled: Bool
  @State private var period = ReportPeriod.lastSevenDays

  var body: some View {
    LedgerContent(demoEnabled: demoEnabled) {
      if presentation.snapshot.isEmpty {
        LedgerEmptyState(
          title: "Chưa có báo cáo", icon: "chart.bar.xaxis",
          description: "Báo cáo được tổng hợp từ chuyến đã hoàn thành và các khoản thu chi."
        )
      } else {
        let report = presentation.report(for: period)
        LedgerCard {
          VStack(alignment: .leading, spacing: 12) {
            Picker("Kỳ báo cáo", selection: $period) {
              ForEach(ReportPeriod.allCases) { period in
                Text(period.title).tag(period)
              }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("reportPeriod")
            RecordDetailRow(
              title: "Lợi nhuận vận hành", value: VND.formatted(report.summary.profit)
            )
            .accessibilityIdentifier("reportProfit")
          }
        }
        RevenueChart(report: report, title: "Thu chi theo ngày")
        FinancialSummaryGrid(summary: report.summary)
        CashSummaryCard(summary: presentation.cash(for: period))
        Text("Lợi nhuận vận hành chưa bao gồm khấu hao xe và chi phí định kỳ chưa cấu hình.")
          .font(.footnote).foregroundStyle(.secondary)
      }
    }
  }
}
