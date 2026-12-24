import SwiftUI

struct SettingsView: View {
  @Binding var demoEnabled: Bool
  var cloudConfigured = false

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
        .foregroundStyle(LedgerStyle.secondaryText)
      }

      Section {
        if !demoEnabled {
          NavigationLink {
            VehiclesView()
          } label: {
            Label("Phương tiện", systemImage: "car.2")
          }
          .accessibilityIdentifier("vehiclesLink")
          NavigationLink {
            CategoryManagementView()
          } label: {
            Label("Danh mục thu chi", systemImage: "tag")
          }
        }
        LabeledContent("Đơn vị tiền tệ", value: "VND")
        LabeledContent("Múi giờ báo cáo", value: "Việt Nam (UTC+7)")
      } header: {
        Text("Sổ thu chi").foregroundStyle(LedgerStyle.secondaryText)
      }
      Section {
        if !demoEnabled {
          NavigationLink {
            LedgerBackupView()
          } label: {
            Label("Sao lưu và khôi phục", systemImage: "externaldrive")
          }
          if cloudConfigured {
            NavigationLink {
              CloudSyncSettingsView()
            } label: {
              Label("Đồng bộ iCloud", systemImage: "icloud")
            }
          }
        }
        NavigationLink {
          LedgerExportView()
        } label: {
          Label("Xuất báo cáo CSV", systemImage: "square.and.arrow.up")
        }
        NavigationLink {
          PrivacySettingsView()
        } label: {
          Label("Quyền riêng tư và khóa sổ", systemImage: "lock.shield")
        }
      } header: {
        Text("Dữ liệu và bảo mật").foregroundStyle(LedgerStyle.secondaryText)
      }
    }
  }
}
