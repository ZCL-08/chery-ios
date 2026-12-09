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
    Group {
      if store.isRestoring {
        LaunchView()
      } else if store.loggedIn {
        MainTabView()
      } else {
        LoginView()
      }
    }
    .animation(.easeInOut, value: store.isRestoring)
    .animation(.easeInOut, value: store.loggedIn)
    .task { await store.restore() }
  }
}

private struct LaunchView: View {
  var body: some View {
    ZStack {
      Theme.heroGradient.ignoresSafeArea()
      VStack(spacing: 18) {
        ZStack {
          RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(Color.white.opacity(0.16))
          Image(systemName: "car.side.fill")
            .font(.system(size: 44, weight: .medium))
            .foregroundColor(.white)
        }
        .frame(width: 88, height: 88)

        Text("风云 A9L 远控")
          .font(.system(size: 26, weight: .bold, design: .rounded))
          .foregroundColor(.white)

        ProgressView()
          .tint(.white)
      }
    }
  }
}
