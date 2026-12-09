import SwiftUI

struct VehicleListView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    NavigationView {
      Group {
        if store.vehicles.isEmpty {
          VStack(spacing: 12) {
            Image(systemName: "car.2")
              .font(.system(size: 42))
              .foregroundColor(Theme.secondary)
            Text("账号下暂无可用车辆")
              .font(.subheadline)
              .foregroundColor(Theme.secondary)
            Button("重新读取") {
              Task { try? await store.loadVehicles() }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Theme.background)
        } else {
          List {
            Section(header: Text("账号下车辆（\(store.vehicles.count)）")) {
              ForEach(store.vehicles) { vehicle in
                NavigationLink {
                  DiagnosticsView(vehicle: vehicle)
                } label: {
                  VehicleRow(vehicle: vehicle)
                }
              }
            }
            Section(header: Text("说明")) {
              Text("多车账号请明确选择车辆。车型诊断展示的字段用于确认 A9L 的协议分流，不会下发任何控制。")
                .font(.caption)
                .foregroundColor(Theme.secondary)
            }
          }
          .listStyle(.insetGrouped)
        }
      }
      .navigationTitle("我的车辆")
      .toolbar {
        ToolbarItem(placement: .navigationBarTrailing) {
          Button {
            Task {
              try? await store.loadVehicles()
              await store.refreshSelected()
            }
          } label: {
            Image(systemName: "arrow.clockwise")
          }
          .disabled(store.refreshing)
        }
      }
      .overlay {
        if store.refreshing {
          ProgressView()
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
      }
    }
  }
}

private struct VehicleRow: View {
  let vehicle: VehicleItem

  var body: some View {
    HStack(spacing: 12) {
      ZStack {
        Circle()
          .fill(Theme.accentSoft)
        Image(systemName: "car.side.fill")
          .font(.system(size: 18, weight: .medium))
          .foregroundColor(Theme.accent)
      }
      .frame(width: 44, height: 44)

      VStack(alignment: .leading, spacing: 4) {
        Text(vehicle.displayName)
          .font(.subheadline.weight(.semibold))
          .foregroundColor(Theme.ink)
        Text("VIN 尾号 \(vehicle.vinSuffix)")
          .font(.caption)
          .foregroundColor(Theme.secondary)
      }
      Spacer()
      StatusChip(text: vehicle.protocolLabel, color: Theme.accent)
    }
    .padding(.vertical, 4)
  }
}

struct DiagnosticsView: View {
  let vehicle: VehicleItem
  @EnvironmentObject private var store: CarStore

  var body: some View {
    List {
      Section(header: Text("协议分流")) {
        infoRow("platform", vehicle.platform)
        infoRow("解析协议", vehicle.protocolLabel)
        infoRow("车辆名称", vehicle.name)
        infoRow("VIN 尾号", vehicle.vinSuffix)
      }

      Section(header: Text("车型字段")) {
        infoRow("vehicleTypeId", vehicle.vehicleTypeId)
        infoRow("autMethod", vehicle.autMethod)
        infoRow("powerType", vehicle.powerType)
        infoRow("supportControl", vehicle.supportControl)
        infoRow("airType", vehicle.airType)
      }

      Section(header: Text("云端快照")) {
        infoRow("接收时间", store.snapshot.serverTimeText)
        infoRow("在线状态", store.snapshot.online ? "云端有数据" : "暂无数据")
        infoRow("动力类型", store.capability?.powertrain ?? "未知")
      }

      Section(header: Text("权限摘要")) {
        if let capability = store.capability {
          ForEach(capability.controls) { item in
            HStack {
              Text(item.title)
              Spacer()
              Text(item.note)
                .font(.caption)
                .foregroundColor(item.serviceListed == false ? Theme.red : Theme.secondary)
            }
          }
        } else {
          Text("尚未读取权限")
            .foregroundColor(Theme.secondary)
        }
      }

      Section(header: Text("原始数据")) {
        DisclosureGroup("车况 JSON（截断）") {
          Text(String(store.rawState.text.prefix(900)))
            .font(.caption2.monospaced())
            .foregroundColor(Theme.secondary)
            .textSelection(.enabled)
        }
        DisclosureGroup("权限 JSON（截断）") {
          Text(String(store.rawPermissions.text.prefix(900)))
            .font(.caption2.monospaced())
            .foregroundColor(Theme.secondary)
            .textSelection(.enabled)
        }
      }

      Section(header: Text("边界")) {
        Text("本页只做只读诊断。功能清单列出不代表硬件或账号授权；未知状态不会自动发起控制探测。")
          .font(.caption)
          .foregroundColor(Theme.secondary)
      }
    }
    .navigationTitle("车型诊断")
    .navigationBarTitleDisplayMode(.inline)
    .task { await store.refresh(vehicle) }
  }

  private func infoRow(_ key: String, _ value: String) -> some View {
    HStack(alignment: .top) {
      Text(key)
        .foregroundColor(Theme.secondary)
      Spacer()
      Text(value.isEmpty ? "—" : value)
        .foregroundColor(Theme.ink)
        .multilineTextAlignment(.trailing)
        .textSelection(.enabled)
    }
    .font(.footnote)
  }
}
