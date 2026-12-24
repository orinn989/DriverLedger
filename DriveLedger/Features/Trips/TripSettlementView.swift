import DriveLedgerDomain
import SwiftUI

struct TripSettlementView: View {
  let tripID: UUID
  @Environment(LedgerViewModel.self) private var ledger
  @State private var mode: CommissionSettlementMode = .separate
  @State private var adding = false
  @State private var savingMode = false
  @State private var deleting: TripPayment?
  @State private var message: String?

  var body: some View {
    let snapshot = ledger.presentation?.snapshot ?? .empty
    Group {
      if let trip = snapshot.trips.first(where: { $0.id == tripID }),
        let reporting = try? LedgerSettlementReporting(snapshot: snapshot),
        let balance = try? reporting.balance(for: tripID)
      {
        List {
          Section("Công nợ chuyến xe") {
            RecordDetailRow(title: "Dự kiến nhận", value: VND.formatted(balance.expectedPayout))
            RecordDetailRow(title: "Đã nhận", value: VND.formatted(balance.received))
            RecordDetailRow(title: "Còn phải thu", value: VND.formatted(balance.receivable))
              .accessibilityIdentifier("tripReceivable")
            RecordDetailRow(
              title: "Hoa hồng còn phải trả", value: VND.formatted(balance.unpaidCommission))
          }
          Section {
            Picker("Hoa hồng", selection: $mode) {
              ForEach(CommissionSettlementMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Button("Lưu cách thanh toán") {
              Task {
                savingMode = true
                defer { savingMode = false }
                do { try await ledger.save(settlement: .init(tripID: tripID, mode: mode)) } catch {
                  message = LedgerErrorMessage.text(for: error)
                }
              }
            }.disabled(savingMode || ledger.demoEnabled)
          } header: {
            Text("Cách trả hoa hồng")
          } footer: {
            Text(
              "Khấu trừ: tiền dự kiến nhận đã trừ hoa hồng. Trả riêng: nhận đủ giá cước và boa, ghi khoản trả hoa hồng riêng. Lợi nhuận chỉ trừ hoa hồng một lần."
            )
          }
          Section("Lịch sử thanh toán") {
            let events = snapshot.payments.filter { $0.tripID == tripID }.sorted {
              $0.date > $1.date
            }
            if events.isEmpty {
              Text("Chưa ghi nhận thanh toán").foregroundStyle(LedgerStyle.secondaryText)
            }
            ForEach(events) { event in
              VStack(alignment: .leading, spacing: 4) {
                Text(event.kind.title).font(.headline)
                Text(event.amount.formatted).monospacedDigit()
                Text(
                  LedgerFormat.date(
                    event.date, style: .dateTime.day().month().year().hour().minute())
                )
                .font(.caption).foregroundStyle(LedgerStyle.secondaryText)
              }
              .accessibilityElement(children: .combine)
              .swipeActions {
                if !ledger.demoEnabled {
                  Button("Xóa", role: .destructive) { deleting = event }
                }
              }
            }
          }
          if trip.status == .completed, !ledger.demoEnabled {
            Button("Ghi thanh toán", systemImage: "banknote") { adding = true }
              .accessibilityIdentifier("addTripPayment")
          } else {
            Text("Hoàn thành chuyến xe để ghi nhận thanh toán.").foregroundStyle(
              LedgerStyle.secondaryText)
          }
        }
        .onAppear { mode = reporting.mode(for: tripID) }
        .sheet(isPresented: $adding) {
          TripPaymentEditorView(trip: trip, mode: reporting.mode(for: tripID), balance: balance) {
            try await ledger.save(payment: $0)
          }
        }
      } else {
        LedgerEmptyState(
          title: "Không có thông tin thanh toán", icon: "banknote",
          description: "Chuyến xe có thể đã bị xóa hoặc dữ liệu chưa tải xong.")
      }
    }
    .navigationTitle("Thanh toán chuyến xe")
    .navigationBarTitleDisplayMode(.inline)
    .confirmationDialog(
      "Xóa ghi nhận thanh toán?",
      isPresented: Binding(
        get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible
    ) {
      Button("Xóa ghi nhận", role: .destructive) {
        if let deleting {
          Task {
            do { try await ledger.deletePayment(id: deleting.id) } catch {
              message = LedgerErrorMessage.text(for: error)
            }
            self.deleting = nil
          }
        }
      }
      Button("Hủy", role: .cancel) { deleting = nil }
    } message: {
      Text("Công nợ sẽ được tính lại. Giá cước và lợi nhuận của chuyến không đổi.")
    }
    .ledgerError($message)
  }
}
private struct TripPaymentEditorView: View {
  let trip: Trip
  let mode: CommissionSettlementMode
  let balance: TripBalance
  let save: @MainActor (TripPayment) async throws -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var kind: TripPaymentKind
  @State private var id = UUID()
  @State private var amount: String
  @State private var date: Date
  @State private var saving = false
  @State private var message: String?

  init(
    trip: Trip, mode: CommissionSettlementMode, balance: TripBalance,
    save: @escaping @MainActor (TripPayment) async throws -> Void
  ) {
    self.trip = trip
    self.mode = mode
    self.balance = balance
    self.save = save
    let kind: TripPaymentKind =
      balance.receivable == 0 && balance.unpaidCommission > 0 ? .commission : .payout
    _kind = State(initialValue: kind)
    _amount = State(
      initialValue: String(kind == .payout ? balance.receivable : balance.unpaidCommission))
    _date = State(initialValue: max(Date(), trip.accountingDate))
  }

  var body: some View {
    NavigationStack {
      Form {
        Picker("Loại thanh toán", selection: $kind) {
          Text(TripPaymentKind.payout.title).tag(TripPaymentKind.payout)
          if mode == .separate {
            Text(TripPaymentKind.commission.title).tag(TripPaymentKind.commission)
          }
        }
        LabeledContent("Số tiền (VND)") {
          TextField("0", text: $amount).keyboardType(.numberPad).multilineTextAlignment(.trailing)
            .accessibilityLabel("Số tiền thanh toán").accessibilityIdentifier("paymentAmount")
        }
        DatePicker("Ngày thanh toán thực tế", selection: $date, in: trip.accountingDate...)
        Text("Có thể ghi từng phần. Không nhập lại khoản này ở Thu chi.")
          .font(.footnote).foregroundStyle(LedgerStyle.secondaryText)
      }
      .disabled(saving)
      .navigationTitle("Ghi thanh toán")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() }.disabled(saving) }
        ToolbarItem(placement: .confirmationAction) {
          Button("Lưu") {
            Task {
              saving = true
              defer { saving = false }
              do {
                try await save(
                  .init(
                    id: id, tripID: trip.id, kind: kind, amount: VND.parseInput(amount), date: date)
                )
                dismiss()
              } catch { message = LedgerErrorMessage.text(for: error) }
            }
          }.disabled(saving).accessibilityIdentifier("saveTripPayment")
        }
      }
      .onChange(of: kind) { _, kind in
        amount = String(kind == .payout ? balance.receivable : balance.unpaidCommission)
      }
      .interactiveDismissDisabled()
      .ledgerError($message)
    }.ledgerPrivacyProtection()
      .environment(\.locale, LedgerFormat.locale)
      .environment(\.calendar, LedgerCalendar.vietnam)
      .environment(\.timeZone, LedgerCalendar.vietnam.timeZone)
  }
}
