import SwiftUI

extension View {
  func ledgerError(_ message: Binding<String?>, title: String = "Không thể hoàn tất") -> some View {
    alert(
      title,
      isPresented: Binding(
        get: { message.wrappedValue != nil },
        set: { if !$0 { message.wrappedValue = nil } })
    ) {
      Button("Đóng", role: .cancel) {}
    } message: {
      Text(message.wrappedValue ?? "")
    }
  }
}

struct DemoBanner: View {
  var body: some View {
    Label("Chế độ demo · Dữ liệu mẫu", systemImage: "flask.fill")
      .font(.footnote.weight(.semibold))
      .foregroundStyle(LedgerStyle.tint)
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(LedgerStyle.tint.opacity(0.09), in: .rect(cornerRadius: 10))
      .accessibilityIdentifier("demoBanner")
  }
}

struct LedgerContent<Content: View>: View {
  let demoEnabled: Bool
  @ViewBuilder var content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: LedgerStyle.spacing) {
        if demoEnabled { DemoBanner() }
        content
      }
      .frame(maxWidth: 600)
      .padding(LedgerStyle.spacing)
      .frame(maxWidth: .infinity)
    }
    .background(LedgerStyle.canvas)
  }
}

struct LedgerStateView<Content: View>: View {
  let state: LedgerLoadState
  let retry: () -> Void
  @ViewBuilder var content: (LedgerPresentation) -> Content

  var body: some View {
    switch state {
    case .loading:
      ProgressView("Đang tải sổ thu chi")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LedgerStyle.canvas)
    case .failed:
      ContentUnavailableView {
        Label("Không thể tải sổ thu chi", systemImage: "exclamationmark.circle")
      } description: {
        Text("Đã xảy ra sự cố khi đọc dữ liệu.")
      } actions: {
        Button(action: retry) {
          Text("Thử lại")
            .frame(minHeight: LedgerStyle.minimumTouchHeight)
        }
        .buttonStyle(.borderedProminent)
        .tint(LedgerStyle.prominentTint)
      }
      .background(LedgerStyle.canvas)
    case .loaded(let presentation):
      content(presentation)
    }
  }
}

struct RecordDetailRow: View {
  let title: String
  let value: String

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.subheadline)
        .foregroundStyle(LedgerStyle.secondaryText)
      Text(value)
    }
    .accessibilityElement(children: .combine)
  }
}

struct LedgerEmptyState: View {
  let title: String
  let icon: String
  let description: String

  var body: some View {
    ContentUnavailableView(title, systemImage: icon, description: Text(description))
  }
}
