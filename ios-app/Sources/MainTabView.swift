import SwiftUI

struct MainTabView: View {
  var body: some View {
    TabView {
      HomeTab()
        .tabItem { Label("首页", systemImage: "house.fill") }
      VehicleListView()
        .tabItem { Label("车辆", systemImage: "car.fill") }
      ProfileView()
        .tabItem { Label("我的", systemImage: "person.fill") }
    }
    .accentColor(Theme.accent)
  }
}

struct HomeTab: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    NavigationView {
      Group {
        if let vehicle = store.selectedVehicle {
          HomeView(vehicle: vehicle)
        } else {
          VStack(spacing: 12) {
            ProgressView()
            Text("正在加载车辆…")
              .font(.footnote)
              .foregroundColor(.secondary)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Theme.background.ignoresSafeArea())
        }
      }
      .navigationBarHidden(true)
    }
    .navigationViewStyle(.stack)
  }
}

struct ProfileView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    NavigationView {
      List {
        Section(header: Text("当前车辆")) {
          if let vehicle = store.selectedVehicle {
            VStack(alignment: .leading, spacing: 4) {
              Text(vehicle.name)
              Text("VIN 尾号 \(String(vehicle.vin.suffix(6)))")
                .font(.caption)
                .foregroundColor(.secondary)
            }
          } else {
            Text("未选择车辆")
              .foregroundColor(.secondary)
          }
        }

        Section(header: Text("说明")) {
          Text("仅操作本人拥有或已授权的车辆；车况是带时间戳的云端快照，未刷新不代表车辆当前状态。")
            .font(.footnote)
            .foregroundColor(.secondary)
        }

        Section {
          Button("退出登录", role: .destructive) {
            store.logout()
          }
        }
      }
      .navigationTitle("我的")
    }
  }
}
