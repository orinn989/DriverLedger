import SwiftUI

struct SettingsView: View {
  @Binding var demoEnabled: Bool

  var body: some View {
    Form {
      Section {
        Toggle(isOn: $demoEnabled) {
          Label("Chế độ demo", systemImage: "flask")
        }
        .accessibilityIdentifier("demoToggle")
      } footer: {
        Text(
          "Bật để khám phá DriveLedger với các chuyến xe và khoản thu chi mẫu. Có thể tắt bất cứ lúc nào."
        )
      }

      Section("Sổ thu chi") {
        if !demoEnabled {
          NavigationLink("Phương tiện", systemImage: "car.2") { VehiclesView() }
            .accessibilityIdentifier("vehiclesLink")
          NavigationLink("Danh mục thu chi", systemImage: "tag") { CategoryManagementView() }
        }
        LabeledContent("Đơn vị tiền tệ", value: "VND")
        LabeledContent("Múi giờ báo cáo", value: "Việt Nam (UTC+7)")
      }
    }
  }
}
