import DriveLedgerDomain
import SwiftUI

struct TripsView: View {
  let trips: [Trip]
  let demoEnabled: Bool

  var body: some View {
    if trips.isEmpty {
      LedgerContent(demoEnabled: demoEnabled) {
        LedgerEmptyState(
          title: "Chưa có chuyến xe", icon: "car.side",
          description: "Lịch sử chuyến xe sẽ hiển thị tại đây."
        )
      }
    } else {
      List {
        if demoEnabled {
          Section { DemoBanner() }
        }
        ForEach(trips) { trip in
          NavigationLink {
            TripDetailView(trip: trip, demoEnabled: demoEnabled)
          } label: {
            TripRow(trip: trip)
          }
        }
      }
      .listStyle(.insetGrouped)
    }
  }
}

struct TripRow: View {
  let trip: Trip
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let layout =
      dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))

    layout {
      VStack(alignment: .leading, spacing: 4) {
        Text("\(trip.start) → \(trip.destination)")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
          .accessibilityLabel("Từ \(trip.start) đến \(trip.destination)")
        Text("\(trip.platform.title) · \(trip.status.title)")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if trip.status == .completed {
        Text(trip.fare.formatted)
          .font(.subheadline.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(.primary)
      }
    }
    .padding(.vertical, 3)
    .accessibilityElement(children: .combine)
  }
}

struct TripDetailView: View {
  let trip: Trip
  let demoEnabled: Bool

  var body: some View {
    List {
      if demoEnabled {
        Section { DemoBanner() }
      }
      Section("Hành trình") {
        RecordDetailRow(title: "Điểm đón", value: trip.start)
        RecordDetailRow(title: "Điểm đến", value: trip.destination)
        RecordDetailRow(
          title: "Khởi hành",
          value: LedgerFormat.date(trip.startedAt, style: .dateTime.day().month().hour().minute())
        )
        if let endedAt = trip.endedAt {
          RecordDetailRow(
            title: "Kết thúc",
            value: LedgerFormat.date(endedAt, style: .dateTime.day().month().hour().minute())
          )
        }
        if let distance = trip.distanceKilometers {
          RecordDetailRow(title: "Quãng đường", value: LedgerFormat.distance(distance))
        }
      }
      Section("Thông tin chuyến") {
        RecordDetailRow(title: "Nền tảng", value: trip.platform.title)
        RecordDetailRow(title: "Trạng thái", value: trip.status.title)
        RecordDetailRow(title: "Giá cước", value: trip.fare.formatted)
        RecordDetailRow(title: "Tiền boa", value: trip.tip.formatted)
        RecordDetailRow(title: "Hoa hồng", value: trip.commission.formatted)
        RecordDetailRow(title: "Chi phí phát sinh", value: trip.additionalExpense.formatted)
      }
    }
    .navigationTitle("Chi tiết chuyến xe")
    .navigationBarTitleDisplayMode(.inline)
  }
}
