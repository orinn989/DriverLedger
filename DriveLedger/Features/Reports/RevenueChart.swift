import Charts
import DriveLedgerDomain
import SwiftUI

struct RevenueChart: View {
  let report: LedgerReport
  let title: String

  @ScaledMetric(relativeTo: .body) private var plotHeight = 150.0
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    LedgerCard {
      VStack(alignment: .leading, spacing: 14) {
        Text(title)
          .font(.headline)
          .accessibilityAddTraits(.isHeader)

        if report.summary.grossRevenue == 0 && report.summary.totalCosts == 0 {
          Text("Chưa có phát sinh thu chi trong kỳ này.")
            .foregroundStyle(LedgerStyle.secondaryText)
        } else {
          chart
          legend
          if report.chartGranularity != .day {
            Text(report.chartGranularity == .week ? "Tổng hợp theo tuần" : "Tổng hợp theo tháng")
              .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
          }
        }
      }
    }
  }

  private var chart: some View {
    let buckets = (try? report.chartBuckets()) ?? []
    return Chart(buckets) { bucket in
      let label = bucketLabel(bucket)
      BarMark(x: .value("Kỳ", label), y: .value("Số tiền", bucket.grossRevenue))
        .position(by: .value("Loại", "Doanh thu"))
        .foregroundStyle(LedgerStyle.tint)
        .accessibilityLabel(Text("\(label), Doanh thu"))
        .accessibilityValue(Text(VND.formatted(bucket.grossRevenue)))

      BarMark(x: .value("Kỳ", label), y: .value("Số tiền", bucket.totalCosts))
        .position(by: .value("Loại", "Chi phí và hoa hồng"))
        .foregroundStyle(LedgerStyle.cost)
        .accessibilityLabel(Text("\(label), Chi phí và hoa hồng"))
        .accessibilityValue(Text(VND.formatted(bucket.totalCosts)))
    }
    .chartXAxis {
      AxisMarks(values: axisLabels(buckets))
    }
    .chartYAxis {
      AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
        AxisGridLine()
        AxisValueLabel {
          if let amount = value.as(Int64.self) {
            Text(amount.formatted(.number.notation(.compactName).locale(LedgerFormat.locale)))
          }
        }
      }
    }
    .frame(height: plotHeight)
    .accessibilityLabel("Biểu đồ doanh thu, chi phí và hoa hồng")
  }

  private func axisLabels(_ buckets: [LedgerChartBucket]) -> [String] {
    let maximumLabels = dynamicTypeSize.isAccessibilitySize ? 3 : 5
    let interval = max(1, (buckets.count + maximumLabels - 1) / maximumLabels)
    return stride(from: 0, to: buckets.count, by: interval).map { bucketLabel(buckets[$0]) }
  }

  private func bucketLabel(_ bucket: LedgerChartBucket) -> String {
    switch report.chartGranularity {
    case .day: LedgerFormat.date(bucket.date, style: .dateTime.day().month(.twoDigits))
    case .week: LedgerFormat.date(bucket.date, style: .dateTime.day().month(.twoDigits).year())
    case .month: LedgerFormat.date(bucket.date, style: .dateTime.month(.twoDigits).year())
    }
  }

  private var legend: some View {
    let layout =
      dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 14))

    return layout {
      legendItem("Doanh thu", color: LedgerStyle.tint)
      legendItem("Chi phí và hoa hồng", color: LedgerStyle.cost)
    }
  }

  private func legendItem(_ title: String, color: Color) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Image(systemName: "circle.fill")
        .font(.system(size: 7))
        .foregroundStyle(color)
        .accessibilityHidden(true)
      Text(title)
        .font(.caption)
        .foregroundStyle(LedgerStyle.secondaryText)
    }
  }
}
