import SwiftUI

@main
struct DriveLedgerApp: App {
  var body: some Scene {
    WindowGroup {
      AppCoordinator(environment: .production)
        #if DEBUG
          .modifier(UITestPresentation())
        #endif
    }
  }
}
