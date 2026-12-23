import DriveLedgerDomain
import SwiftUI

struct FinancialSummaryGrid: View {
  let summary: FinancialSummary
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    LazyVGrid(
      columns: Array(
        repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
        count: dynamicTypeSize.isAccessibilitySize ? 1 : 2),
      spacing: 12
    ) {
      FinancialSummaryCard(
        title: "Doanh thu gộp", value: VND.formatted(summary.grossRevenue),
        icon: "arrow.down.left", tint: LedgerStyle.positive
      )
      FinancialSummaryCard(
        title: "Chi phí vận hành", value: VND.formatted(summary.operatingExpenses),
        icon: "arrow.up.right", tint: LedgerStyle.cost
      )
      FinancialSummaryCard(
        title: "Chuyến hoàn thành",
        value: summary.completedTrips.formatted(.number.locale(LedgerFormat.locale)),
        icon: "car.side", tint: LedgerStyle.tint
      )
      FinancialSummaryCard(
        title: "Quãng đường",
        value: summary.hasRecordedDistance
          ? LedgerFormat.distance(summary.distanceKilometers) : "Chưa ghi nhận",
        icon: "road.lanes", tint: LedgerStyle.tint
      )
      FinancialSummaryCard(
        title: "Doanh thu / chuyến",
        value: summary.averageTripRevenue.map(VND.formatted) ?? "Chưa có chuyến",
        icon: "banknote", tint: LedgerStyle.positive
      )
      FinancialSummaryCard(
        title: "Lợi nhuận / chuyến",
        value: summary.averageProfitPerTrip.map(VND.formatted) ?? "Chưa có chuyến",
        icon: "chart.line.uptrend.xyaxis", tint: LedgerStyle.tint
      )
      FinancialSummaryCard(
        title: "Hoa hồng nền tảng", value: VND.formatted(summary.commission),
        icon: "percent", tint: LedgerStyle.cost
      )
    }
  }
}
