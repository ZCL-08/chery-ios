import Foundation
import CheryVehicleSDK

struct VehicleItem: Identifiable {
  let vin: String
  let platform: String
  let name: String

  var id: String { vin }

  /// platform 0/1/2 对应 ntsp/dtsp/stsp，必须与车辆一致。
  var protocolName: String {
    switch platform {
    case "1": return "dtsp"
    case "2": return "stsp"
    default: return "ntsp"
    }
  }
}

struct TyreItem: Identifiable {
  let position: String
  let pressure: String
  let temperature: String
  let status: String

  var id: String { position }

  var title: String {
    switch position {
    case "front_left": return "左前"
    case "front_right": return "右前"
    case "rear_left": return "左后"
    case "rear_right": return "右后"
    default: return position
    }
  }

  var isWarning: Bool { status == "warning" }
  var isUnknown: Bool { status == "unknown" }
}

@MainActor
final class CarStore: ObservableObject {
  @Published var loggedIn = false
  @Published var vehicles: [VehicleItem] = []
  @Published var tyres: [TyreItem] = []
  @Published var tyreWarning: Bool?
  @Published var busy = false
  @Published var message = ""

  private var client: CheryClient?

  func login(phone: String, password: String) async {
    guard !busy else { return }
    busy = true
    message = ""
    defer { busy = false }
    do {
      let instance = try CheryClient(config: .bundled())
      try await instance.login(phone: phone, password: password)
      client = instance
      loggedIn = true
      try await loadVehicles()
    } catch {
      message = describe(error)
    }
  }

  func logout() {
    client = nil
    loggedIn = false
    vehicles = []
    tyres = []
    tyreWarning = nil
    message = ""
  }

  func loadVehicles() async throws {
    guard let client else { return }
    let cars = try await client.vehicles()
    vehicles = cars.compactMap { car in
      let vin = car["vin"].text
      guard !vin.isEmpty else { return nil }
      let name = car["vehicleName"].text
      return VehicleItem(
        vin: vin,
        platform: car["platform"].text,
        name: name.isEmpty ? "车辆 \(vin.suffix(6))" : name
      )
    }
  }

  func refresh(_ vehicle: VehicleItem) async {
    guard let client, !busy else { return }
    busy = true
    message = ""
    defer { busy = false }
    do {
      let state = try await client.state(vin: vehicle.vin)
      let health = try VehicleHealth.normalize(state, protocolName: vehicle.protocolName)
      tyres = (health["tyres"].array ?? []).map { tyre in
        TyreItem(
          position: tyre["position"].text,
          pressure: readable(tyre["pressure_kpa"], unit: "kPa"),
          temperature: readable(tyre["temperature_c"], unit: "°C"),
          status: tyre["status"].text
        )
      }
      if case .bool(let warning) = health["tyre_warning"] {
        tyreWarning = warning
      } else {
        tyreWarning = nil
      }
    } catch {
      message = describe(error)
    }
  }

  func lock(_ vehicle: VehicleItem) async {
    guard let client, !busy else { return }
    busy = true
    message = ""
    defer { busy = false }
    do {
      let ticket = try await client.lock(vin: vehicle.vin)
      let receipt = try await client.waitForCommand(ticket)
      message = "锁车回执：\(receipt.status)"
    } catch {
      message = describe(error)
    }
  }

  private func readable(_ value: JSON, unit: String) -> String {
    let text = value.text
    return text.isEmpty ? "未知" : "\(text) \(unit)"
  }

  private func describe(_ error: Error) -> String {
    if let cheryError = error as? CheryError {
      return cheryError.description
    }
    return error.localizedDescription
  }
}
