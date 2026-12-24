import SwiftUI

private struct LedgerPrivacyKey: EnvironmentKey {
  static let defaultValue: AppPrivacyController? = nil
}
extension EnvironmentValues {
  var ledgerPrivacy: AppPrivacyController? {
    get { self[LedgerPrivacyKey.self] }
    set { self[LedgerPrivacyKey.self] = newValue }
  }
}
private struct LedgerPrivacyProtection: ViewModifier {
  @Environment(\.ledgerPrivacy) private var privacy
  @Environment(\.scenePhase) private var phase
  func body(content: Content) -> some View {
    content
      .allowsHitTesting(privacy?.locked != true && (privacy == nil || phase == .active))
      .accessibilityHidden(privacy?.locked == true || (privacy != nil && phase != .active))
      .overlay {
        if let privacy, privacy.locked {
          LedgerLockScreen().environment(privacy)
        } else if privacy != nil && phase != .active {
          LedgerStyle.canvas.ignoresSafeArea()
        }
      }
  }
}
extension View {
  func ledgerPrivacyProtection() -> some View { modifier(LedgerPrivacyProtection()) }
}
struct PrivacySettingsView: View {
  @Environment(AppPrivacyController.self) private var privacy

  var body: some View {
    Form {
      Section {
        Toggle(
          "Khóa sổ thu chi",
          isOn: Binding(
            get: { privacy.enabled }, set: { value in Task { await privacy.setEnabled(value) } })
        )
        .disabled(privacy.authenticating)
      } footer: {
        Text(
          "Dùng Face ID, Touch ID hoặc mã khóa của thiết bị khi mở lại ứng dụng. DriveLedger không lưu mã khóa hoặc dữ liệu sinh trắc học."
        )
      }
    }
    .navigationTitle("Quyền riêng tư")
    .ledgerError(Binding(get: { privacy.message }, set: { privacy.message = $0 }))
  }
}
struct LedgerLockScreen: View {
  @Environment(AppPrivacyController.self) private var privacy
  var body: some View {
    ContentUnavailableView {
      Label("Sổ thu chi đã khóa", systemImage: "lock.fill")
    } description: {
      Text("Xác thực bằng thiết bị để xem sổ thu chi.")
    } actions: {
      Button("Mở khóa") { Task { await privacy.unlock() } }
        .buttonStyle(.borderedProminent).disabled(privacy.authenticating)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(LedgerStyle.canvas)
    .ledgerError(Binding(get: { privacy.message }, set: { privacy.message = $0 }))
  }
}
