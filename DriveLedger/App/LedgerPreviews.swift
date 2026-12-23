#if DEBUG
  import DriveLedgerDomain
  import SwiftUI

  private struct LedgerPreview<Content: View>: View {
    let demoEnabled: Bool
    let content: (LedgerPresentation) -> Content

    var body: some View {
      let date = Date(timeIntervalSince1970: 1_800_000_000)

      NavigationStack {
        LedgerStateView(state: state(at: date), retry: {}, content: content)
      }
      .tint(LedgerStyle.tint)
      .environment(\.locale, LedgerFormat.locale)
    }

    private func state(at date: Date) -> LedgerLoadState {
      do {
        let snapshot = demoEnabled ? try DemoLedgerRepository(asOf: date).loadSnapshot() : .empty
        return .loaded(try LedgerPresentation(snapshot: snapshot, asOf: date))
      } catch {
        return .failed
      }
    }
  }

  #Preview("Tổng quan · Demo") {
    LedgerPreview(demoEnabled: true) {
      DashboardView(presentation: $0, demoEnabled: true, enableDemo: {}, showReports: {})
        .navigationTitle("Tổng quan")
    }
  }

  #Preview("Tổng quan · Sổ trống") {
    LedgerPreview(demoEnabled: false) {
      DashboardView(presentation: $0, demoEnabled: false, enableDemo: {}, showReports: {})
        .navigationTitle("Tổng quan")
    }
  }

  #Preview("Tổng quan · Tối · Chữ lớn") {
    LedgerPreview(demoEnabled: true) {
      DashboardView(presentation: $0, demoEnabled: true, enableDemo: {}, showReports: {})
        .navigationTitle("Tổng quan")
    }
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
  }

  #Preview("Báo cáo · Demo") {
    LedgerPreview(demoEnabled: true) {
      ReportsView(presentation: $0, demoEnabled: true)
        .navigationTitle("Báo cáo")
    }
  }

  #Preview("Tổng quan · Lỗi tải") {
    NavigationStack {
      LedgerStateView(state: .failed, retry: {}) { _ in EmptyView() }
        .navigationTitle("Tổng quan")
    }
    .tint(LedgerStyle.tint)
  }
#endif
