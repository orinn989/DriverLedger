import SwiftUI
import UIKit

enum LedgerStyle {
  // Opaque secondary text retains contrast on both grouped and card surfaces.
  static let secondaryText = Color(
    uiColor: UIColor { traits in
      UIColor(white: traits.userInterfaceStyle == .dark ? 0.72 : 0.35, alpha: 1)
    })

  @MainActor
  static func configureTabBarAppearance() {
    let appearance = UITabBarAppearance()
    appearance.configureWithOpaqueBackground()
    appearance.backgroundColor = .systemBackground
    for item in [
      appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
      appearance.compactInlineLayoutAppearance,
    ] {
      item.normal.iconColor = .label
      item.normal.titleTextAttributes = [.foregroundColor: UIColor.label]
    }
    UITabBar.appearance().standardAppearance = appearance
    UITabBar.appearance().scrollEdgeAppearance = appearance
  }

  private static var indigo: UIColor {
    UIColor(red: 79.0 / 255, green: 70.0 / 255, blue: 229.0 / 255, alpha: 1)
  }

  static let tint = Color(
    uiColor: UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 0.67, green: 0.65, blue: 1, alpha: 1)
        : indigo
    })

  static let prominentTint = Color(uiColor: indigo)

  static let positive = Color(
    uiColor: UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 0.43, green: 0.87, blue: 0.73, alpha: 1)
        : UIColor(red: 0.04, green: 0.44, blue: 0.33, alpha: 1)
    })

  static let cost = Color(
    uiColor: UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 1, green: 0.68, blue: 0.57, alpha: 1)
        : UIColor(red: 0.66, green: 0.25, blue: 0.19, alpha: 1)
    })

  static let hero = Color(red: 0.15, green: 0.12, blue: 0.39)
  static let canvas = Color(uiColor: .systemGroupedBackground)
  static let surface = Color(uiColor: .secondarySystemGroupedBackground)
  static let corner: CGFloat = 20
  static let spacing: CGFloat = 16
  static let minimumTouchHeight: CGFloat = 44
}

struct LedgerCard<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    content
      .padding(LedgerStyle.spacing)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(LedgerStyle.surface, in: .rect(cornerRadius: LedgerStyle.corner))
      .overlay {
        RoundedRectangle(cornerRadius: LedgerStyle.corner)
          .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
          .allowsHitTesting(false)
      }
  }
}
