import SwiftUI

struct VehicleListView: View {
  @EnvironmentObject private var store: CarStore

  var body: some View {
    NavigationView {
      List(store.vehicles) { vehicle in
        NavigationLink(destination: HomeView(vehicle: vehicle)) {
          VStack(alignment: .leading, spacing: 4) {
            Text(vehicle.name)
              .font(.headline)
            Text("VIN 尾号 \(String(vehicle.vin.suffix(6)))")
              .font(.caption)
              .foregroundColor(.secondary)
          }
        }
        .simultaneousGesture(TapGesture().onEnded {
          store.selectedVehicle = vehicle
        })
      }
      .navigationTitle("我的车辆")
      .toolbar {
        ToolbarItem(placement: .navigationBarTrailing) {
          Button("退出") { store.logout() }
        }
      }
      .overlay {
        if store.busy {
          ProgressView()
        }
      }
    }
  }
}
