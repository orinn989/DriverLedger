import DriveLedgerDomain
import SwiftUI

struct FinancialSummaryCard: View {
  let title: String
  let value: String
  let icon: String
  let tint: Color

  var body: some View {
    LedgerCard {
      VStack(alignment: .leading, spacing: 10) {
        Image(systemName: icon)
          .font(.callout.weight(.semibold))
          .foregroundStyle(tint)
          .padding(8)
          .background(tint.opacity(0.12), in: .rect(cornerRadius: 9))
          .accessibilityHidden(true)
        Text(title)
          .font(.subheadline)
          .foregroundStyle(LedgerStyle.secondaryText)
        Text(value)
          .font(.title3.weight(.semibold))
          .monospacedDigit()
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

struct CashSummaryCard: View {
  let summary: CashSummary

  var body: some View {
    LedgerCard {
      VStack(alignment: .leading, spacing: 12) {
        Text("Dòng tiền thực tế").font(.headline).accessibilityAddTraits(.isHeader)
        RecordDetailRow(title: "Đã thu", value: VND.formatted(summary.received))
        RecordDetailRow(title: "Đã chi", value: VND.formatted(summary.spent))
        RecordDetailRow(title: "Dòng tiền ròng", value: VND.formatted(summary.net))
        RecordDetailRow(title: "Còn phải thu", value: VND.formatted(summary.receivable))
        RecordDetailRow(
          title: "Hoa hồng còn phải trả", value: VND.formatted(summary.unpaidCommission))
        Text(
          "Dòng tiền theo ngày thanh toán; công nợ tính đến cuối kỳ. Hoàn thành chuyến không đồng nghĩa với đã nhận tiền."
        )
        .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
      }
    }
  }
}
