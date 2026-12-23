import DriveLedgerDomain
import SwiftUI

struct TransactionsView: View {
  let transactions: [LedgerTransaction]
  let demoEnabled: Bool

  var body: some View {
    if transactions.isEmpty {
      LedgerContent(demoEnabled: demoEnabled) {
        LedgerEmptyState(
          title: "Chưa có khoản thu chi", icon: "wallet.bifold",
          description: "Các khoản thu và chi sẽ hiển thị tại đây."
        )
      }
    } else {
      List {
        if demoEnabled {
          Section { DemoBanner() }
        }
        ForEach(transactions) { transaction in
          NavigationLink {
            TransactionDetailView(transaction: transaction, demoEnabled: demoEnabled)
          } label: {
            TransactionRow(transaction: transaction)
          }
        }
      }
      .listStyle(.insetGrouped)
    }
  }
}

struct TransactionRow: View {
  let transaction: LedgerTransaction
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let layout =
      dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
    let income = transaction.kind == .income
    let amount = VND.formatted(income ? transaction.amount.amount : -transaction.amount.amount)

    layout {
      VStack(alignment: .leading, spacing: 4) {
        Text(transaction.title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
        Text(LedgerFormat.date(transaction.date, style: .dateTime.day().month().hour().minute()))
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Text(income ? "+\(amount)" : amount)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(income ? LedgerStyle.positive : LedgerStyle.cost)
        .monospacedDigit()
        .accessibilityLabel("\(transaction.kind.title), \(transaction.amount.formatted)")
    }
    .padding(.vertical, 3)
    .accessibilityElement(children: .combine)
  }
}

struct TransactionDetailView: View {
  let transaction: LedgerTransaction
  let demoEnabled: Bool

  var body: some View {
    List {
      if demoEnabled {
        Section { DemoBanner() }
      }
      Section("Thông tin thu chi") {
        RecordDetailRow(title: "Nội dung", value: transaction.title)
        RecordDetailRow(title: "Loại", value: transaction.kind.title)
        RecordDetailRow(title: "Số tiền", value: transaction.amount.formatted)
        RecordDetailRow(
          title: "Ngày ghi nhận",
          value: LedgerFormat.date(
            transaction.date, style: .dateTime.day().month().year().hour().minute())
        )
      }
    }
    .navigationTitle("Chi tiết thu chi")
    .navigationBarTitleDisplayMode(.inline)
  }
}
