import SwiftUI

struct VehicleDetailView: View {
  let vehicle: VehicleItem
  @EnvironmentObject private var store: CarStore

  var body: some View {
    List {
      Section {
        if store.tyres.isEmpty {
          Text("暂无数据，点击下方按钮读取车况")
            .foregroundColor(.secondary)
        } else {
          ForEach(store.tyres) { tyre in
            HStack {
              Text(tyre.title)
              Spacer()
              VStack(alignment: .trailing, spacing: 2) {
                Text(tyre.pressure)
                  .font(.body.monospacedDigit())
                Text(tyre.temperature)
                  .font(.caption)
                  .foregroundColor(.secondary)
              }
              Circle()
                .fill(dotColor(for: tyre))
                .frame(width: 10, height: 10)
            }
          }
        }
      } header: {
        Text("胎压")
      } footer: {
        Text(footerText)
      }

      Section {
        Button("读取车况") {
          Task { await store.refresh(vehicle) }
        }
        Button("锁车") {
          Task { await store.lock(vehicle) }
        }
        .disabled(store.busy)

        if !store.message.isEmpty {
          Text(store.message)
            .font(.footnote)
            .foregroundColor(.secondary)
        }
      }
    }
    .navigationTitle(vehicle.name)
    .refreshable { await store.refresh(vehicle) }
    .task { await store.refresh(vehicle) }
    .overlay {
      if store.busy {
        ProgressView()
      }
    }
  }

  private var footerText: String {
    guard let warning = store.tyreWarning else {
      return "部分数据未知；未知不代表正常"
    }
    return warning ? "存在胎压告警" : "四轮胎压正常"
  }

  private func dotColor(for tyre: TyreItem) -> Color {
    if tyre.isWarning { return .red }
    if tyre.isUnknown { return .gray }
    return .green
  }
}
