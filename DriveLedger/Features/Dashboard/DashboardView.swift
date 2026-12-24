import DriveLedgerDomain
import SwiftUI

struct DashboardView: View {
  let presentation: LedgerPresentation
  let demoEnabled: Bool
  let enableDemo: () -> Void
  let showReports: () -> Void
  var saveTrip: TripSaveAction? = nil
  var deleteTrip: TripDeleteAction? = nil
  var saveTransaction: TransactionSaveAction? = nil
  var deleteTransaction: TransactionDeleteAction? = nil

  var body: some View {
    LedgerContent(demoEnabled: demoEnabled) {
      Text(LedgerFormat.date(presentation.asOf, style: .dateTime.weekday(.wide).day().month(.wide)))
        .font(.subheadline.weight(.medium))
        .foregroundStyle(LedgerStyle.secondaryText)

      if presentation.snapshot.isEmpty {
        emptyLedger
      } else {
        overview
      }
    }
  }

  private var emptyLedger: some View {
    LedgerCard {
      VStack(alignment: .leading, spacing: 14) {
        Image(systemName: "steeringwheel")
          .font(.title2.weight(.semibold))
          .foregroundStyle(LedgerStyle.tint)
          .padding(12)
          .background(LedgerStyle.tint.opacity(0.12), in: .rect(cornerRadius: 12))
          .accessibilityHidden(true)
        Text("Sổ thu chi của bạn")
          .font(.title2.bold())
          .accessibilityAddTraits(.isHeader)
        Text(
          "Chưa có chuyến xe hoặc khoản thu chi. Mở chế độ demo để xem tổng quan và báo cáo với dữ liệu mẫu."
        )
        .foregroundStyle(LedgerStyle.secondaryText)
        if !demoEnabled {
          Button(action: enableDemo) {
            Text("Xem chế độ demo")
              .frame(minHeight: LedgerStyle.minimumTouchHeight)
          }
          .buttonStyle(.borderedProminent)
          .tint(LedgerStyle.prominentTint)
          .accessibilityIdentifier("enableDemo")
        }
      }
    }
  }

  private var overview: some View {
    let today = presentation.report(for: .today).summary
    let week = presentation.report(for: .lastSevenDays)
    let month = presentation.report(for: .thisMonth).summary

    return Group {
      ProfitHero(profit: today.profit)
      FinancialSummaryGrid(summary: today)
      CashSummaryCard(summary: presentation.cash(for: .today))
      RevenueChart(report: week, title: "7 ngày qua")
      LedgerCard {
        VStack(alignment: .leading, spacing: 12) {
          Text("Tháng này")
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
          RecordDetailRow(title: "Lợi nhuận vận hành", value: VND.formatted(month.profit))
          Button(action: showReports) {
            Label("Xem báo cáo", systemImage: "arrow.right")
              .frame(minHeight: LedgerStyle.minimumTouchHeight)
          }
          .buttonStyle(.bordered)
          .accessibilityIdentifier("dashboardReports")
        }
      }
      DashboardActivity(
        trips: Array(presentation.trips.prefix(3)),
        transactions: Array(presentation.transactions.prefix(3)),
        demoEnabled: demoEnabled, saveTrip: saveTrip, deleteTrip: deleteTrip,
        categories: presentation.snapshot.categories,
        assignments: presentation.snapshot.assignments,
        saveTransaction: saveTransaction, deleteTransaction: deleteTransaction
      )
    }
  }
}

private struct ProfitHero: View {
  let profit: Int64

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label("Lợi nhuận vận hành hôm nay", systemImage: "chart.line.uptrend.xyaxis")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.84))
      Text(VND.formatted(profit))
        .font(.system(.largeTitle, design: .rounded, weight: .bold))
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
    }
    .foregroundStyle(.white)
    .padding(22)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(LedgerStyle.hero, in: .rect(cornerRadius: LedgerStyle.corner))
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("todayProfit")
  }
}
