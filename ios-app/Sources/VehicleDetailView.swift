import SwiftUI

@MainActor
struct HomeView: View {
  let vehicle: VehicleItem
  @EnvironmentObject private var store: CarStore

  private var snapshot: CarSnapshot { store.snapshot }

  var body: some View {
    ScrollView {
      VStack(spacing: 12) {
        header
        heroCard
        updateRow
        rangeCard
        quickCard
        moreGrid
        tyreCard

        if !store.errorMessage.isEmpty {
          banner(store.errorMessage, color: Theme.red)
        } else if !store.message.isEmpty {
          banner(store.message, color: Theme.teal)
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
      if store.refreshing {
        ProgressView()
          .padding(18)
          .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
      }
    }
  }

  // MARK: 顶部

  private var header: some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 4) {
        Text(vehicle.displayName)
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundColor(Theme.ink)
        HStack(spacing: 6) {
          Circle()
            .fill(snapshot.online ? Color(red: 0.20, green: 0.78, blue: 0.36) : Color.gray)
            .frame(width: 7, height: 7)
          Text(snapshot.online ? "在线" : "离线")
            .font(.footnote)
            .foregroundColor(.secondary)
        }
      }
      Spacer()
      NavigationLink {
        CommandCenterView()
      } label: {
        Image(systemName: "bell")
          .font(.system(size: 20, weight: .medium))
          .foregroundColor(Theme.ink)
          .frame(width: 40, height: 40)
          .background(Color.black.opacity(0.04), in: Circle())
      }
    }
  }

  // MARK: 车辆图卡

  private var heroCard: some View {
    Image("CarHero")
      .resizable()
      .scaledToFill()
      .frame(height: 150)
      .clipped()
      .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .stroke(Color.white.opacity(0.12), lineWidth: 1)
      )
      .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 5)
  }

  private var updateRow: some View {
    HStack(spacing: 8) {
      Image(systemName: "clock")
      Text("更新于 \(updatedText)")
      Spacer()
      Button {
        Task { await store.refresh(vehicle) }
      } label: {
        HStack(spacing: 4) {
          Image(systemName: "arrow.clockwise")
          Text("刷新")
        }
      }
      .disabled(store.refreshing)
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
          .font(.system(size: 28, weight: .bold, design: .rounded))
          .foregroundColor(Theme.ink)
        Text("km")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Divider()

      HStack(alignment: .top, spacing: 14) {
        energyColumn(
          icon: "bolt.car.fill", title: "纯电",
          percent: snapshot.batteryPercent, range: snapshot.batteryRange,
          color: Color(red: 0.18, green: 0.36, blue: 1.0)
        )
        Rectangle()
          .fill(Color.secondary.opacity(0.15))
          .frame(width: 1, height: 66)
        energyColumn(
          icon: "fuelpump.fill", title: "燃油",
          percent: snapshot.fuelPercent, range: snapshot.fuelRange,
          color: Color(red: 0.98, green: 0.62, blue: 0.18)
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
          .foregroundColor(Theme.ink)
      }
    }
    .padding(16)
    .cardBackground()
  }

  private func energyColumn(icon: String, title: String, percent: Double?, range: String, color: Color) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 5) {
        Image(systemName: icon)
        Text(title)
        Spacer()
        Text(percentText(percent))
          .foregroundColor(Theme.ink)
      }
      .font(.caption)
      .foregroundColor(.secondary)

      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(range)
          .font(.system(size: 22, weight: .bold, design: .rounded))
          .foregroundColor(Theme.ink)
        Text("km")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      ProgressBar(value: (percent ?? 0) / 100, color: color)
    }
    .frame(maxWidth: .infinity)
  }

  // MARK: 快捷控制

  private var quickCard: some View {
    VStack(spacing: 14) {
      HStack(spacing: 0) {
        quickItem("lock.fill", "车锁", lockText, tint: Theme.accent)
        quickItem("speaker.wave.2.fill", "闪光鸣笛", "寻车", tint: Theme.teal)
        quickItem("square.split.1x2", "车窗", windowText, tint: Theme.accent)
        quickItem("car.rear.fill", "尾门", tailgateText, tint: Theme.orange)
      }

      HStack(spacing: 6) {
        Circle().fill(Theme.accent).frame(width: 5, height: 5)
        Circle().fill(Color.secondary.opacity(0.25)).frame(width: 5, height: 5)
        Spacer()
        NavigationLink {
          ControlsView()
        } label: {
          HStack(spacing: 2) {
            Text("自定义")
              .font(.caption)
            Image(systemName: "chevron.right")
              .font(.caption2)
          }
          .foregroundColor(Theme.accent)
        }
      }
    }
    .padding(16)
    .cardBackground()
  }

  private func quickItem(_ icon: String, _ title: String, _ subtitle: String, tint: Color) -> some View {
    NavigationLink {
      ControlsView()
    } label: {
      VStack(spacing: 8) {
        ZStack {
          Circle()
            .fill(Color.black.opacity(0.04))
            .frame(width: 48, height: 48)
          Image(systemName: icon)
            .font(.system(size: 19, weight: .medium))
            .foregroundColor(tint)
        }
        Text(title)
          .font(.footnote)
          .foregroundColor(Theme.ink)
        Text(subtitle)
          .font(.caption2)
          .foregroundColor(.secondary)
      }
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(.plain)
  }

  // MARK: 功能网格

  private var moreGrid: some View {
    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
      NavigationLink {
        ControlsView()
      } label: {
        tile("snowflake", "空调", airText, tint: Theme.teal)
      }
      .buttonStyle(.plain)

      NavigationLink {
        ControlsView()
      } label: {
        tile("person.fill", "座椅", "加热 / 通风", tint: Theme.orange)
      }
      .buttonStyle(.plain)

      NavigationLink {
        ControlsView()
      } label: {
        tile("bolt.fill", "充电", "未连接", tint: Color(red: 0.98, green: 0.69, blue: 0.21))
      }
      .buttonStyle(.plain)

      NavigationLink {
        ControlsView()
      } label: {
        tile("ellipsis", "更多", "全部功能", tint: Theme.accent)
      }
      .buttonStyle(.plain)
    }
  }

  private func tile(_ icon: String, _ title: String, _ subtitle: String, tint: Color) -> some View {
    HStack(spacing: 12) {
      ZStack {
        Circle()
          .fill(Color.black.opacity(0.04))
          .frame(width: 44, height: 44)
        Image(systemName: icon)
          .font(.system(size: 18, weight: .medium))
          .foregroundColor(tint)
      }
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.subheadline)
          .foregroundColor(Theme.ink)
        Text(subtitle)
          .font(.caption)
          .foregroundColor(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(14)
    .cardBackground(radius: 18)
  }

  // MARK: 胎压

  private var tyreCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("胎压")
          .font(.headline)
          .foregroundColor(Theme.ink)
        Spacer()
        Text(tyreSummary)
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
                .foregroundColor(tyre.isWarning ? Theme.red : Theme.ink)
              Text(tyre.temperature)
                .font(.caption2)
                .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(tyre.isWarning ? Theme.red.opacity(0.08) : Theme.muted,
                        in: RoundedRectangle(cornerRadius: 10))
          }
        }
      }
    }
    .padding(16)
    .cardBackground()
  }

  private func banner(_ text: String, color: Color) -> some View {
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

  private var tyreSummary: String {
    guard let warning = store.tyreWarning else { return "未知" }
    return warning ? "有告警" : "正常"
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
