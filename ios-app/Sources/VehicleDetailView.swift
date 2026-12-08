import SwiftUI

enum Theme {
  static let background = Color(red: 0.95, green: 0.96, blue: 0.98)
  static let card = Color.white
  static let accent = Color(red: 0.20, green: 0.33, blue: 0.95)
  static let blue = Color(red: 0.24, green: 0.40, blue: 0.98)
  static let orange = Color(red: 0.96, green: 0.60, blue: 0.16)
  static let iconBackground = Color(red: 0.95, green: 0.96, blue: 0.98)
  static let muted = Color(red: 0.96, green: 0.97, blue: 0.99)
}

@MainActor
struct HomeView: View {
  let vehicle: VehicleItem
  @EnvironmentObject private var store: CarStore

  private var snapshot: CarSnapshot { store.snapshot }

  var body: some View {
    ScrollView {
      VStack(spacing: 14) {
        header
        carHero
        updateRow
        rangeCard
        quickCard
        moreCard
        tyreCard
        if !store.message.isEmpty {
          Text(store.message)
            .font(.footnote)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
      }
      .padding(.horizontal, 16)
      .padding(.top, 8)
      .padding(.bottom, 28)
    }
    .background(Theme.background.ignoresSafeArea())
    .task { await store.refresh(vehicle) }
    .refreshable { await store.refresh(vehicle) }
    .overlay {
      if store.busy {
        ProgressView()
          .padding(20)
          .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
      }
    }
  }

  // MARK: 顶部

  private var header: some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 7) {
        HStack(spacing: 8) {
          Text(vehicle.name)
            .font(.system(size: 28, weight: .bold))
          Image(systemName: "arrow.left.arrow.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.secondary)
        }
        HStack(spacing: 6) {
          Circle()
            .fill(snapshot.online ? Color.green : Color.gray)
            .frame(width: 7, height: 7)
          Text(snapshot.online ? "在线" : "离线")
            .font(.footnote)
            .foregroundColor(.secondary)
        }
      }
      Spacer()
      Button {
      } label: {
        Image(systemName: "bell")
          .font(.system(size: 19, weight: .medium))
          .foregroundColor(.primary)
      }
    }
    .padding(.top, 6)
  }

  // MARK: 车辆图（无版权图片，用占位图形）

  private var carHero: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 24)
        .fill(Color(red: 0.93, green: 0.95, blue: 0.98))
      Image(systemName: "car.side.fill")
        .font(.system(size: 108, weight: .regular))
        .foregroundColor(Color(red: 0.55, green: 0.12, blue: 0.16))
    }
    .frame(height: 190)
  }

  private var updateRow: some View {
    HStack(spacing: 8) {
      Image(systemName: "clock")
      Text("更新于 \(updatedText)")
      Spacer()
      Rectangle()
        .fill(Color.secondary.opacity(0.25))
        .frame(width: 1, height: 12)
      Button {
        Task { await store.refresh(vehicle) }
      } label: {
        HStack(spacing: 4) {
          Image(systemName: "arrow.clockwise")
          Text("刷新")
        }
      }
    }
    .font(.caption)
    .foregroundColor(.secondary)
    .padding(.horizontal, 4)
  }

  private var updatedText: String {
    guard let date = snapshot.updatedAt else { return "—" }
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.unitsStyle = .full
    return formatter.localizedString(for: date, relativeTo: Date())
  }

  // MARK: 续航卡片

  private var rangeCard: some View {
    VStack(spacing: 14) {
      HStack(alignment: .firstTextBaseline) {
        Text("综合续航")
          .font(.subheadline)
          .foregroundColor(.secondary)
        Spacer()
        Text(snapshot.totalRange)
          .font(.system(size: 26, weight: .semibold, design: .rounded))
        Text("km")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Divider()

      HStack(alignment: .top, spacing: 14) {
        energyColumn(
          icon: "bolt.car.fill", title: "纯电",
          percent: snapshot.batteryPercent, range: snapshot.batteryRange, color: Theme.blue
        )
        Rectangle()
          .fill(Color.secondary.opacity(0.15))
          .frame(width: 1, height: 64)
        energyColumn(
          icon: "fuelpump.fill", title: "燃油",
          percent: snapshot.fuelPercent, range: snapshot.fuelRange, color: Theme.orange
        )
      }

      Divider()

      HStack {
        Image(systemName: "gauge")
          .font(.caption)
          .foregroundColor(.secondary)
        Text("总里程")
          .font(.subheadline)
          .foregroundColor(.secondary)
        Spacer()
        Text("\(snapshot.odometer) km")
          .font(.subheadline.monospacedDigit())
      }
    }
    .padding(16)
    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
  }

  private func energyColumn(icon: String, title: String, percent: Double?, range: String, color: Color) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 5) {
        Image(systemName: icon)
        Text(title)
        Spacer()
        Text(percentText(percent))
          .foregroundColor(.primary)
      }
      .font(.caption)
      .foregroundColor(.secondary)

      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(range)
          .font(.system(size: 22, weight: .semibold, design: .rounded))
        Text("km")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      ProgressBar(value: (percent ?? 0) / 100, color: color)
    }
    .frame(maxWidth: .infinity)
  }

  // MARK: 快捷操作

  private var quickCard: some View {
    VStack(spacing: 14) {
      HStack(spacing: 0) {
        quickAction("lock.fill", "车锁", lockText) {
          Task { await store.lock(vehicle) }
        }
        quickAction("speaker.wave.2.fill", "闪灯鸣笛", "寻车") {
          Task { await store.runControl(vehicle, action: "find_car", title: "寻车") }
        }
        quickAction("square.split.1x2", "车窗", windowText) {
          Task {
            await store.runControl(
              vehicle, action: "window",
              params: ["controlType": .string("0")], title: "关窗")
          }
        }
        quickAction("car.rear.fill", "尾门", tailgateText) {
        }
      }

      HStack(spacing: 6) {
        Circle().fill(Theme.accent).frame(width: 5, height: 5)
        Circle().fill(Color.secondary.opacity(0.25)).frame(width: 5, height: 5)
        Spacer()
        Text("自定义")
          .font(.caption)
          .foregroundColor(Theme.accent)
        Image(systemName: "chevron.right")
          .font(.caption2)
          .foregroundColor(Theme.accent)
      }
    }
    .padding(16)
    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
  }

  private func quickAction(_ icon: String, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 7) {
        ZStack {
          Circle()
            .fill(Theme.iconBackground)
            .frame(width: 48, height: 48)
          Image(systemName: icon)
            .font(.system(size: 19, weight: .medium))
            .foregroundColor(.primary)
        }
        Text(title)
          .font(.footnote)
          .foregroundColor(.primary)
        Text(subtitle)
          .font(.caption2)
          .foregroundColor(.secondary)
      }
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(.plain)
  }

  // MARK: 更多功能

  private var moreCard: some View {
    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
      tile("snowflake", "空调", airText)
      tile("person.fill", "座椅", "加热 / 通风")
      tile("bolt.car.fill", "充电", "未连接")
      tile("ellipsis", "更多", "全部功能")
    }
  }

  private func tile(_ icon: String, _ title: String, _ subtitle: String) -> some View {
    HStack(spacing: 12) {
      ZStack {
        Circle()
          .fill(Theme.iconBackground)
          .frame(width: 44, height: 44)
        Image(systemName: icon)
          .font(.system(size: 18, weight: .medium))
      }
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.subheadline)
        Text(subtitle)
          .font(.caption)
          .foregroundColor(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(14)
    .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
  }

  // MARK: 胎压

  private var tyreCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("胎压")
          .font(.headline)
        Spacer()
        Text(store.tyreSummary)
          .font(.caption)
          .foregroundColor(.secondary)
      }

      if store.tyres.isEmpty {
        Text("暂无胎压数据")
          .font(.footnote)
          .foregroundColor(.secondary)
      } else {
        HStack(spacing: 8) {
          ForEach(store.tyres) { tyre in
            VStack(spacing: 5) {
              Text(tyre.title)
                .font(.caption2)
                .foregroundColor(.secondary)
              Text(tyre.pressure)
                .font(.caption.monospacedDigit())
              Text(tyre.temperature)
                .font(.caption2)
                .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(Theme.muted, in: RoundedRectangle(cornerRadius: 10))
          }
        }
      }
    }
    .padding(16)
    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
  }

  // MARK: 文案

  private var lockText: String {
    guard let locked = snapshot.locked else { return "未知" }
    return locked ? "已锁车" : "未锁车"
  }

  private var windowText: String {
    guard let closed = snapshot.windowClosed else { return "未知" }
    return closed ? "已关" : "已开"
  }

  private var tailgateText: String {
    guard let closed = snapshot.tailgateClosed else { return "未知" }
    return closed ? "已关" : "已开"
  }

  private var airText: String {
    guard let on = snapshot.airOn else { return "未知" }
    return on ? "已开启" : "已关闭"
  }

  private func percentText(_ value: Double?) -> String {
    guard let value else { return "—" }
    return "\(Int(value.rounded()))%"
  }
}

private struct ProgressBar: View {
  let value: Double
  let color: Color

  var body: some View {
    GeometryReader { geometry in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.secondary.opacity(0.12))
        Capsule()
          .fill(color)
          .frame(width: geometry.size.width * max(0, min(1, value)))
      }
    }
    .frame(height: 4)
  }
}
