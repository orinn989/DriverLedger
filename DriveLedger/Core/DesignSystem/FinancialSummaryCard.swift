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
          .foregroundStyle(.secondary)
        Text(value)
          .font(.title3.weight(.semibold))
          .monospacedDigit()
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }
}
