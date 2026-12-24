import DriveLedgerDomain
import SwiftUI
import UIKit

private enum AppTab: Hashable {
  case dashboard, trips, transactions, reports, settings
}
@MainActor
struct AppCoordinator: View {
  @AppStorage("DriveLedgerDemoEnabled") private var demoEnabled = false
  @State private var tab: AppTab = .dashboard
  @State private var reloadCount = 0
  @State private var ledger: LedgerViewModel
  @State private var privacy = AppPrivacyController()
  @Environment(\.scenePhase) private var scenePhase

  init(environment: AppEnvironment) {
    _ledger = State(initialValue: LedgerViewModel(environment: environment))
  }

  var body: some View {
    let request = LoadRequest(demoEnabled: demoEnabled, reloadCount: reloadCount)

    TabView(selection: $tab) {
      NavigationStack {
        ledgerContent { presentation in
          DashboardView(
            presentation: presentation, demoEnabled: demoEnabled,
            enableDemo: { demoEnabled = true }, showReports: { tab = .reports },
            saveTrip: { try await ledger.save(trip: $0) },
            deleteTrip: { try await ledger.deleteTrip(id: $0) },
            saveTransaction: { try await ledger.save(transaction: $0, categoryID: $1) },
            deleteTransaction: { try await ledger.deleteTransaction(id: $0) }
          )
        }
        .navigationTitle("Tổng quan")
      }
      .toolbarBackground(LedgerStyle.surface, for: .tabBar)
      .toolbarBackground(.visible, for: .tabBar)
      .tabItem { Label("Tổng quan", systemImage: "square.grid.2x2") }
      .tag(AppTab.dashboard)

      NavigationStack {
        ledgerContent { presentation in
          TripsView(
            trips: presentation.trips, demoEnabled: demoEnabled,
            save: { try await ledger.save(trip: $0) },
            delete: { try await ledger.deleteTrip(id: $0) })
        }
        .navigationTitle("Chuyến xe")
      }
      .toolbarBackground(LedgerStyle.surface, for: .tabBar)
      .toolbarBackground(.visible, for: .tabBar)
      .tabItem { Label("Chuyến xe", systemImage: "car.side") }
      .tag(AppTab.trips)

      NavigationStack {
        ledgerContent { presentation in
          TransactionsView(
            transactions: presentation.transactions, demoEnabled: demoEnabled,
            categories: presentation.snapshot.categories,
            assignments: presentation.snapshot.assignments,
            save: { try await ledger.save(transaction: $0, categoryID: $1) },
            delete: { try await ledger.deleteTransaction(id: $0) })
        }
        .navigationTitle("Thu chi")
      }
      .toolbarBackground(LedgerStyle.surface, for: .tabBar)
      .toolbarBackground(.visible, for: .tabBar)
      .tabItem { Label("Thu chi", systemImage: "wallet.bifold") }
      .tag(AppTab.transactions)

      NavigationStack {
        ledgerContent { presentation in
          ReportsView(presentation: presentation, demoEnabled: demoEnabled)
        }
        .navigationTitle("Báo cáo")
      }
      .toolbarBackground(LedgerStyle.surface, for: .tabBar)
      .toolbarBackground(.visible, for: .tabBar)
      .tabItem { Label("Báo cáo", systemImage: "chart.bar.xaxis") }
      .tag(AppTab.reports)

      NavigationStack {
        SettingsView(demoEnabled: $demoEnabled, cloudConfigured: ledger.cloudConfigured)
          .navigationTitle("Cá nhân")
      }
      .toolbarBackground(LedgerStyle.surface, for: .tabBar)
      .toolbarBackground(.visible, for: .tabBar)
      .tabItem { Label("Cá nhân", systemImage: "person.crop.circle") }
      .tag(AppTab.settings)
    }
    .id(demoEnabled)
    .tint(LedgerStyle.tint)
    .environment(\.locale, LedgerFormat.locale)
    .environment(\.calendar, LedgerCalendar.vietnam)
    .environment(\.timeZone, LedgerCalendar.vietnam.timeZone)
    .environment(ledger)
    .environment(privacy)
    .environment(\.ledgerPrivacy, privacy)
    .allowsHitTesting(!privacy.locked && scenePhase == .active)
    .accessibilityHidden(privacy.locked || scenePhase != .active)
    .overlay {
      if privacy.locked {
        LedgerLockScreen().environment(privacy)
      } else if scenePhase != .active {
        LedgerStyle.canvas.ignoresSafeArea()
      }
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background { privacy.lock() }
    }
    .task(id: request) {
      await ledger.load(demoEnabled: request.demoEnabled)
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
    ) { _ in
      reloadCount += 1
    }
  }

  private func ledgerContent<Content: View>(
    @ViewBuilder _ content: @escaping (LedgerPresentation) -> Content
  ) -> some View {
    LedgerStateView(
      state: ledger.demoEnabled == demoEnabled ? ledger.state : .loading,
      retry: { reloadCount += 1 }, content: content
    )
  }

  private struct LoadRequest: Equatable {
    let demoEnabled: Bool
    let reloadCount: Int
  }
}
