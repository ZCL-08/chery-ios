import SwiftUI

private struct ControlAction: Identifiable {
  let id = UUID()
  let key: String
  let title: String
  let subtitle: String
  let icon: String
  let tint: Color
  let run: (CarStore, VehicleItem) async -> Void
}

struct ControlsView: View {
  @EnvironmentObject private var store: CarStore
  @State private var temperature = 24
  @State private var pendingAction: ControlAction?
  @State private var showConfirm = false

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        header
        if let vehicle = store.selectedVehicle {
          capabilityBanner
          temperatureCard

          actionSection("常用", actions: commonActions, vehicle: vehicle)
          actionSection("舒适", actions: comfortActions, vehicle: vehicle)
          actionSection("车身", actions: bodyActions, vehicle: vehicle)

          if !store.errorMessage.isEmpty {
            notice(store.errorMessage, color: Theme.red)
          } else if !store.message.isEmpty {
            notice(store.message, color: Theme.teal)
          }
        } else {
          Text("尚未选择车辆")
            .foregroundColor(Theme.secondary)
            .frame(maxWidth: .infinity)
            .padding(40)
        }
      }
      .padding(16)
      .padding(.bottom, 28)
    }
    .background(Theme.background.ignoresSafeArea())
    .navigationTitle("远控")
    .alert("确认执行", isPresented: $showConfirm, presenting: pendingAction) { action in
      Button("取消", role: .cancel) {}
      Button("执行 \(action.title)") {
        let selected = action
        if let vehicle = store.selectedVehicle {
          Task { await selected.run(store, vehicle) }
        }
      }
    } message: { action in
      Text("即将向 \(store.selectedVehicle?.name ?? "车辆") 下发“\(action.title)”。指令只发送一次；受理后请在命令中心查看最终回执。")
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("远程控制")
        .font(.system(size: 26, weight: .bold, design: .rounded))
        .foregroundColor(Theme.ink)
      Text("所有操作均需二次确认，结果未知时不会自动重发。")
        .font(.footnote)
        .foregroundColor(Theme.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var capabilityBanner: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: "shield.checkered")
        .foregroundColor(Theme.accent)
      VStack(alignment: .leading, spacing: 3) {
        Text("能力门禁")
          .font(.footnote.weight(.semibold))
          .foregroundColor(Theme.ink)
        Text("未列出的功能会被禁用；“待确认”表示服务端尚未给出明确清单，执行结果以回执为准。")
          .font(.caption)
          .foregroundColor(Theme.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(12)
    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 14))
  }

  private var temperatureCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Image(systemName: "thermometer")
          .foregroundColor(Theme.orange)
        Text("空调目标温度")
          .font(.subheadline.weight(.semibold))
          .foregroundColor(Theme.ink)
        Spacer()
        Text("\(temperature)℃")
          .font(.system(size: 22, weight: .bold, design: .rounded))
          .foregroundColor(Theme.orange)
      }
      Stepper("", value: $temperature, in: 16...32)
        .labelsHidden()
    }
    .padding(14)
    .cardBackground()
  }

  private func actionSection(_ title: String, actions: [ControlAction], vehicle: VehicleItem) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(title)
        .font(.subheadline.weight(.semibold))
        .foregroundColor(Theme.ink)

      LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
        ForEach(actions) { action in
          actionCard(action, vehicle: vehicle)
        }
      }
    }
  }

  private func actionCard(_ action: ControlAction, vehicle: VehicleItem) -> some View {
    let disabled = isDisabled(action.key) || store.commandInFlight
    return Button {
      pendingAction = action
      showConfirm = true
    } label: {
      VStack(alignment: .leading, spacing: 10) {
        ZStack {
          Circle()
            .fill(action.tint.opacity(0.12))
          Image(systemName: action.icon)
            .font(.system(size: 19, weight: .semibold))
            .foregroundColor(action.tint)
        }
        .frame(width: 42, height: 42)

        Text(action.title)
          .font(.subheadline.weight(.semibold))
          .foregroundColor(Theme.ink)
        Text(action.subtitle)
          .font(.caption2)
          .foregroundColor(Theme.secondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(14)
      .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 18, style: .continuous)
          .stroke(Color.black.opacity(0.05), lineWidth: 1)
      )
      .opacity(disabled ? 0.5 : 1)
    }
    .buttonStyle(.plain)
    .disabled(disabled)
  }

  private func notice(_ text: String, color: Color) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: color == Theme.red ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
      Text(text)
        .font(.footnote)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .foregroundColor(color)
    .padding(12)
    .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
  }

  private func isDisabled(_ key: String) -> Bool {
    guard let item = store.capability?.item(key) else { return false }
    if !item.sdkSupported { return true }
    if item.serviceListed == false { return true }
    return false
  }

  private func subtitle(_ key: String, fallback: String) -> String {
    store.capability?.item(key)?.note ?? fallback
  }

  private var commonActions: [ControlAction] {
    [
      ControlAction(key: "lock", title: "锁车", subtitle: subtitle("lock", fallback: "车门上锁"),
                    icon: "lock.fill", tint: Theme.accent) { store, vehicle in
        await store.lock(vehicle)
      },
      ControlAction(key: "unlock", title: "解锁", subtitle: subtitle("unlock", fallback: "需确认环境安全"),
                    icon: "lock.open.fill", tint: Theme.orange) { store, vehicle in
        await store.unlock(vehicle)
      },
      ControlAction(key: "find_car", title: "寻车", subtitle: subtitle("find_car", fallback: "闪灯鸣笛"),
                    icon: "speaker.wave.2.fill", tint: Theme.teal) { store, vehicle in
        await store.findCar(vehicle)
      },
      ControlAction(key: "window", title: "关窗", subtitle: subtitle("window", fallback: "关闭全部车窗"),
                    icon: "square.split.1x2", tint: Theme.accent) { store, vehicle in
        await store.closeWindows(vehicle)
      },
    ]
  }

  private var comfortActions: [ControlAction] {
    [
      ControlAction(key: "air", title: "开启空调", subtitle: "目标 \(temperature)℃，15 分钟",
                    icon: "snowflake", tint: Theme.teal) { store, vehicle in
        await store.air(vehicle, temperature: temperature, on: true)
      },
      ControlAction(key: "air", title: "关闭空调", subtitle: subtitle("air", fallback: "关闭座舱空调"),
                    icon: "wind", tint: Theme.secondary) { store, vehicle in
        await store.air(vehicle, temperature: temperature, on: false)
      },
      ControlAction(key: "seat", title: "主驾加热", subtitle: subtitle("seat", fallback: "2 档加热"),
                    icon: "person.fill", tint: Theme.orange) { store, vehicle in
        await store.seatHeating(vehicle, level: 2)
      },
      ControlAction(key: "seat", title: "关闭加热", subtitle: "主驾座椅 0 档",
                    icon: "person.crop.square", tint: Theme.secondary) { store, vehicle in
        await store.seatHeating(vehicle, level: 0)
      },
    ]
  }

  private var bodyActions: [ControlAction] {
    [
      ControlAction(key: "tailgate", title: "开启尾门", subtitle: subtitle("tailgate", fallback: "请先确认周围安全"),
                    icon: "car.rear.fill", tint: Theme.orange) { store, vehicle in
        await store.tailgate(vehicle, mode: "open")
      },
      ControlAction(key: "tailgate", title: "关闭尾门", subtitle: "电动尾门关闭",
                    icon: "car.rear", tint: Theme.accent) { store, vehicle in
        await store.tailgate(vehicle, mode: "close")
      },
      ControlAction(key: "sunroof", title: "关闭天窗", subtitle: subtitle("sunroof", fallback: "整窗关闭"),
                    icon: "square.on.square", tint: Theme.teal) { store, vehicle in
        await store.sunroofClose(vehicle)
      },
    ]
  }
}
