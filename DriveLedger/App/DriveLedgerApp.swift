import SwiftUI

@main
@MainActor
struct DriveLedgerApp: App {
  init() { LedgerStyle.configureTabBarAppearance() }

  var body: some Scene {
    WindowGroup {
      AppCoordinator(environment: .production)
        #if DEBUG
          .modifier(UITestPresentation())
        #endif
    }
  }
}
