import SwiftUI

struct MainTabView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    TabView {
      NavigationView {
        HomeTabContent()
      }
      .navigationViewStyle(.stack)
      .tabItem { Label("首页", systemImage: "house.fill") }

      VehicleListView()
        .tabItem { Label("车辆", systemImage: "car.fill") }

      NavigationView {
        ProfileView()
      }
      .navigationViewStyle(.stack)
      .tabItem { Label("我的", systemImage: "person.fill") }
    }
    .accentColor(Theme.accent)
  }
}

private struct HomeTabContent: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    Group {
      if let vehicle = store.selectedVehicle {
        HomeView(vehicle: vehicle)
      } else {
        VStack(spacing: 12) {
          ProgressView()
          Text("正在读取车辆…")
            .font(.footnote)
            .foregroundColor(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
      }
    }
    .navigationBarHidden(true)
  }
}

struct ProfileView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    List {
      Section(header: Text("当前车辆")) {
        if let vehicle = store.selectedVehicle {
          VStack(alignment: .leading, spacing: 5) {
            Text(vehicle.displayName)
              .font(.headline)
            Text("VIN 尾号 \(vehicle.vinSuffix) · \(vehicle.protocolLabel)")
              .font(.caption)
              .foregroundColor(Theme.secondary)
          }
          NavigationLink("车型与协议诊断") {
            DiagnosticsView(vehicle: vehicle)
          }
          NavigationLink("远程控制") {
            ControlsView()
          }
          NavigationLink("命令中心") {
            CommandCenterView()
          }
        } else {
          Text("未选择车辆")
            .foregroundColor(Theme.secondary)
        }
      }

      Section(header: Text("能力概览")) {
        if let capability = store.capability {
          HStack {
            Text("动力类型")
            Spacer()
            Text(capability.powertrain)
              .foregroundColor(Theme.secondary)
          }
          HStack {
            Text("协议")
            Spacer()
            Text(capability.platform.uppercased())
              .foregroundColor(Theme.secondary)
          }
          HStack {
            Text("剩余指令")
            Spacer()
            Text("\(store.commands.filter { !$0.isFinal }.count)")
              .foregroundColor(Theme.secondary)
          }
        } else {
          Text("尚未读取车型能力")
            .foregroundColor(Theme.secondary)
        }
      }

      Section(header: Text("数据与安全")) {
        Text("车况是带时间戳的云端快照，接口成功不代表车辆刚刚刷新。指令受理不等于执行成功，超时不会自动重发。")
          .font(.footnote)
          .foregroundColor(Theme.secondary)
        Button("清空命令记录", role: .destructive) {
          store.clearCommands()
        }
      }

      Section {
        Button("退出登录", role: .destructive) {
          Task { await store.logout() }
        }
      }

      Section(header: Text("关于")) {
        Text("非官方云端协议客户端。仅用于本人拥有或已合法授权的账号和车辆；商业使用需另行确认服务方授权。")
          .font(.caption)
          .foregroundColor(Theme.secondary)
      }
    }
    .navigationTitle("我的")
  }
}
