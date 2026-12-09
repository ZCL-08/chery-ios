import SwiftUI

struct CommandCenterView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    Group {
      if store.commands.isEmpty {
        VStack(spacing: 12) {
          Image(systemName: "clock.arrow.circlepath")
            .font(.system(size: 42))
            .foregroundColor(Theme.secondary)
          Text("暂无指令记录")
            .font(.subheadline)
            .foregroundColor(Theme.secondary)
          Text("发起远控后，这里会保留票据与回执状态。")
            .font(.caption)
            .foregroundColor(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
      } else {
        List {
          Section(header: Text("指令历史（\(store.commands.count)）")) {
            ForEach(store.commands) { record in
              CommandRow(record: record)
            }
          }
          Section(header: Text("说明")) {
            Text("已受理只表示服务端收到请求；只有匹配 VIN 与 seq/sendId 的最终回执才能确认执行结果。超时记录不会被自动重发。")
              .font(.caption)
              .foregroundColor(Theme.secondary)
          }
        }
        .listStyle(.insetGrouped)
      }
    }
    .navigationTitle("命令中心")
    .toolbar {
      ToolbarItem(placement: .navigationBarTrailing) {
        Button {
          Task { await store.refreshPendingCommands() }
        } label: {
          Image(systemName: "arrow.clockwise")
        }
      }
      ToolbarItem(placement: .navigationBarLeading) {
        Button("清空") {
          store.clearCommands()
        }
        .foregroundColor(Theme.red)
      }
    }
    .refreshable { await store.refreshPendingCommands() }
    .overlay {
      if store.commandInFlight {
        ProgressView()
          .padding(16)
          .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
      }
    }
  }
}

private struct CommandRow: View {
  let record: CommandRecord

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(record.title)
          .font(.subheadline.weight(.semibold))
          .foregroundColor(Theme.ink)
        Spacer()
        StatusChip(text: record.displayStatus, color: statusColor)
      }
      HStack(spacing: 10) {
        Text("VIN 尾号 \(record.vinSuffix)")
        Text("·")
        Text(record.action)
        Spacer()
        Text(record.createdAt, style: .time)
      }
      .font(.caption)
      .foregroundColor(Theme.secondary)

      if !record.message.isEmpty {
        Text(record.message)
          .font(.caption2)
          .foregroundColor(record.status == "failed" ? Theme.red : Theme.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !record.resultCode.isEmpty {
        Text("结果码 \(record.resultCode)")
          .font(.caption2)
          .foregroundColor(Theme.secondary)
      }
    }
    .padding(.vertical, 6)
  }

  private var statusColor: Color {
    switch record.status {
    case "success": return Theme.teal
    case "failed": return Theme.red
    case "intermediate", "pending": return Theme.orange
    default: return Theme.secondary
    }
  }
}
