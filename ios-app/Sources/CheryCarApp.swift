import SwiftUI

@main
@MainActor
struct CheryCarApp: App {
  @StateObject private var store = CarStore()

  var body: some Scene {
    WindowGroup {
      RootView()
        .environmentObject(store)
        .preferredColorScheme(.light)
    }
  }
}

struct RootView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    if store.loggedIn {
      MainTabView()
    } else {
      LoginView()
    }
  }
}
