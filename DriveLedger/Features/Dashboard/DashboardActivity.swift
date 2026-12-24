import DriveLedgerDomain
import SwiftUI

struct DashboardActivity: View {
  let trips: [Trip]
  let transactions: [LedgerTransaction]
  let demoEnabled: Bool
  var saveTrip: TripSaveAction? = nil
  var deleteTrip: TripDeleteAction? = nil
  var categories: [LedgerCategory] = []
  var assignments: [TransactionCategoryAssignment] = []
  var saveTransaction: TransactionSaveAction? = nil
  var deleteTransaction: TransactionDeleteAction? = nil

  var body: some View {
    if !trips.isEmpty {
      LedgerCard {
        VStack(alignment: .leading, spacing: 0) {
          activityTitle("Chuyến gần đây")
          ForEach(trips) { trip in
            Divider()
            NavigationLink {
              TripDetailView(
                trip: trip, demoEnabled: demoEnabled, save: saveTrip, delete: deleteTrip)
            } label: {
              TripRow(trip: trip)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    if !transactions.isEmpty {
      LedgerCard {
        VStack(alignment: .leading, spacing: 0) {
          activityTitle("Thu chi gần đây")
          ForEach(transactions) { transaction in
            Divider()
            NavigationLink {
              TransactionDetailView(
                transaction: transaction, demoEnabled: demoEnabled, categories: categories,
                categoryID: assignments.first { $0.transactionID == transaction.id }?.categoryID,
                save: saveTransaction, delete: deleteTransaction)
            } label: {
              TransactionRow(transaction: transaction)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
  }

  private func activityTitle(_ title: String) -> some View {
    Text(title)
      .font(.headline)
      .accessibilityAddTraits(.isHeader)
      .padding(.bottom, 12)
  }
}
