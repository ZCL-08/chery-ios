import Foundation
import CheryVehicleSDK

// MARK: - 展示模型

struct VehicleItem: Identifiable, Equatable {
  let vin: String
  let platform: String
  let name: String
  let raw: JSON

  var id: String { vin }
  var vinSuffix: String { String(vin.suffix(6)) }
  var displayName: String { "风云A9L" }

  /// platform 0/1/2 对应 ntsp/dtsp/stsp，必须与车辆一致。
  var protocolName: String {
    switch platform {
    case "1": return "dtsp"
    case "2": return "stsp"
    default: return "ntsp"
    }
  }

  var protocolLabel: String {
    switch protocolName {
    case "dtsp": return "DTSP"
    case "stsp": return "STSP"
    default: return "NTSP"
    }
  }

  var vehicleTypeId: String { raw["vehicleTypeId"].text }
  var autMethod: String { raw["autMethod"].text }
  var powerType: String { raw["powerType"].text }
  var supportControl: String { raw["supportControl"].text }
  var airType: String { raw["airType"].text }
}

struct TyreItem: Identifiable, Equatable {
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

struct CarSnapshot {
  var online = false
  var totalRange = "—"
  var batteryPercent: Double?
  var batteryRange = "—"
  var fuelPercent: Double?
  var fuelRange = "—"
  var odometer = "—"
  var locked: Bool?
  var windowClosed: Bool?
  var tailgateClosed: Bool?
  var airOn: Bool?
  var updatedAt: Date?
  var serverTimeText = "—"
}

struct CapabilityItem: Identifiable, Equatable {
  let key: String
  let title: String
  let sdkSupported: Bool
  let serviceListed: Bool?
  let note: String

  var id: String { key }
}

struct CapabilityView {
  let platform: String
  let powertrain: String
  let supportsRemote: Bool?
  let controls: [CapabilityItem]

  func item(_ key: String) -> CapabilityItem? { controls.first { $0.key == key } }
}

struct CommandRecord: Codable, Identifiable, Equatable {
  let id: UUID
  let ticket: CommandTicket
  let title: String
  let action: String
  let createdAt: Date
  var status: String
  var resultCode: String
  var message: String
  var updatedAt: Date

  init(ticket: CommandTicket, title: String, action: String) {
    self.id = UUID()
    self.ticket = ticket
    self.title = title
    self.action = action
    self.createdAt = Date()
    self.status = ticket.accepted ? "pending" : "unknown"
    self.resultCode = ""
    self.message = ""
    self.updatedAt = Date()
  }

  var vinSuffix: String { String(ticket.vin.suffix(6)) }
  var isFinal: Bool { ["success", "failed"].contains(status) }

  var displayStatus: String {
    switch status {
    case "success": return "执行成功"
    case "failed": return "执行失败"
    case "intermediate": return "执行中"
    case "pending": return "已受理"
    case "unknown": return "结果未知"
    default: return status
    }
  }

  mutating func apply(_ result: CommandResult) {
    status = result.status
    resultCode = result.result
    message = result.message
    updatedAt = Date()
  }
}

private func triBool(_ value: JSON) -> Bool? {
  if case .bool(let value) = value { return value }
  return nil
}

// MARK: - 状态中心

@MainActor
final class CarStore: ObservableObject {
  @Published var loggedIn = false
  @Published var isRestoring = true
  @Published var authenticating = false
  @Published var refreshing = false
  @Published var commandInFlight = false

  @Published var vehicles: [VehicleItem] = []
  @Published var selectedVehicle: VehicleItem?
  @Published var snapshot = CarSnapshot()
  @Published var tyres: [TyreItem] = []
  @Published var tyreWarning: Bool?
  @Published var health: JSON = .null
  @Published var rawState: JSON = .null
  @Published var rawPermissions: JSON = .null
  @Published var capability: CapabilityView?
  @Published var commands: [CommandRecord] = []

  @Published var message = ""
  @Published var errorMessage = ""

  private var client: CheryClient?
  private let ticketVault = TicketVault()

  private static let intFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 0
    return formatter
  }()

  private static let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateStyle = .none
    formatter.timeStyle = .medium
    return formatter
  }()

  private static let capabilitySpecs: [(key: String, title: String)] = [
    ("lock", "车门锁"),
    ("unlock", "车门解锁"),
    ("find_car", "闪灯鸣笛寻车"),
    ("window", "车窗"),
    ("air", "空调"),
    ("tailgate", "电动尾门"),
    ("seat", "座椅加热通风"),
    ("sunroof", "天窗"),
    ("charge_start_stop_control", "充电启停"),
  ]

  // MARK: 生命周期

  func restore() async {
    isRestoring = true
    defer { isRestoring = false }
    do {
      guard let data = try KeychainStore.load(service: .session) else { return }
      let session = try JSONDecoder().decode(Session.self, from: data)
      let restored = try makeClient()
      try await restored.importSession(session)
      do {
        _ = try await restored.vehicles()
      } catch let error as CheryError {
        guard case .authentication = error else { throw error }
        try await restored.refreshAppToken()
        _ = try await restored.vehicles()
      }
      client = restored
      loggedIn = true
      try await loadVehicles()
      await refreshSelected()
      loadCommands()
      await refreshPendingCommands()
    } catch {
      client = nil
      loggedIn = false
      errorMessage = "本地登录态不可用，请重新登录"
      try? KeychainStore.delete(service: .session)
    }
  }

  func logout() async {
    if let client {
      try? await client.clearSession()
      _ = await client.exportSession()
    }
    try? KeychainStore.delete(service: .session)
    try? KeychainStore.delete(service: .commands)
    ticketVault.removeAll()
    client = nil
    loggedIn = false
    vehicles = []
    selectedVehicle = nil
    snapshot = CarSnapshot()
    tyres = []
    tyreWarning = nil
    health = .null
    rawState = .null
    rawPermissions = .null
    capability = nil
    commands = []
    message = ""
    errorMessage = ""
  }

  // MARK: 登录

  func loginPassword(phone: String, password: String) async {
    guard !authenticating else { return }
    authenticating = true
    defer { authenticating = false }
    clearNotice()
    do {
      let instance = try ensureClient()
      try await instance.login(phone: phone, password: password)
      try await finishLogin(instance)
    } catch {
      handle(error)
    }
  }

  func loginSMS(phone: String, code: String) async {
    guard !authenticating else { return }
    authenticating = true
    defer { authenticating = false }
    clearNotice()
    do {
      let instance = try ensureClient()
      try await instance.loginSMS(phone: phone, code: code)
      try await finishLogin(instance)
    } catch {
      handle(error)
    }
  }

  func completeSlider(phone: String, result: Result<SliderSession, Error>) async {
    switch result {
    case .success(let session):
      do {
        let instance = try ensureClient()
        _ = try await instance.sendSMSCode(phone: phone, slider: session)
        message = "验证码已发送，请注意查收"
      } catch {
        handle(error)
      }
    case .failure:
      message = "已取消安全验证"
    }
  }

  private func finishLogin(_ instance: CheryClient) async throws {
    client = instance
    try await persistSession()
    loggedIn = true
    try await loadVehicles()
    await refreshSelected()
    loadCommands()
    await refreshPendingCommands()
  }

  // MARK: 车辆与车况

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
        name: name.isEmpty ? "车辆 \(String(vin.suffix(6)))" : name,
        raw: car
      )
    }
    if selectedVehicle == nil || !vehicles.contains(where: { $0.id == selectedVehicle?.id }) {
      selectedVehicle = vehicles.first { $0.name.localizedCaseInsensitiveContains("A9") }
        ?? vehicles.first
    }
  }

  func refreshSelected() async {
    guard let selectedVehicle else { return }
    await refresh(selectedVehicle)
  }

  func refresh(_ vehicle: VehicleItem) async {
    guard let client, !refreshing else { return }
    refreshing = true
    defer { refreshing = false }
    clearNotice()
    do {
      let state: JSON
      do {
        state = try await client.state(vin: vehicle.vin)
      } catch let error as CheryError {
        guard case .authentication = error else { throw error }
        try await client.refreshAppToken()
        state = try await client.state(vin: vehicle.vin)
      }
      let permissions = try await client.permissions(vin: vehicle.vin)

      snapshot = makeSnapshot(from: state, platform: vehicle.protocolName)
      rawState = state
      rawPermissions = permissions
      health = (try? VehicleHealth.normalize(state, protocolName: vehicle.protocolName)) ?? .null

      let normalised = health
      tyres = (normalised["tyres"].array ?? []).map { tyre in
        TyreItem(
          position: tyre["position"].text,
          pressure: readable(tyre["pressure_kpa"], unit: "kPa"),
          temperature: readable(tyre["temperature_c"], unit: "°C"),
          status: tyre["status"].text
        )
      }
      if case .bool(let warning) = normalised["tyre_warning"] {
        tyreWarning = warning
      } else {
        tyreWarning = nil
      }
      capability = buildCapability(vehicle: vehicle, permissions: permissions)
    } catch {
      handle(error)
    }
  }

  // MARK: 远控

  func lock(_ vehicle: VehicleItem) async {
    await submit(title: "锁车", action: "lock", vin: vehicle.vin) { client in
      try await client.lock(vin: vehicle.vin)
    }
  }

  func unlock(_ vehicle: VehicleItem) async {
    await submit(title: "解锁", action: "unlock", vin: vehicle.vin) { client in
      try await client.unlock(vin: vehicle.vin, allowUnverified: true)
    }
  }

  func findCar(_ vehicle: VehicleItem) async {
    await submit(title: "闪灯鸣笛寻车", action: "find_car", vin: vehicle.vin) { client in
      try await client.submitUnverified(
        action: "find_car",
        params: ["controlType": .number(3)],
        vin: vehicle.vin,
        allowUnverified: true
      )
    }
  }

  func closeWindows(_ vehicle: VehicleItem) async {
    await submit(title: "关闭车窗", action: "window", vin: vehicle.vin) { client in
      try await client.controlWindows(mode: "close", vin: vehicle.vin)
    }
  }

  func air(_ vehicle: VehicleItem, temperature: Int, on: Bool) async {
    let title = on ? "开启空调 \(temperature)℃" : "关闭空调"
    await submit(title: title, action: "air", vin: vehicle.vin) { client in
      var params: [String: JSON] = [
        "airType": .string("0"),
        "airControlType": .string(on ? "1" : "0"),
      ]
      if on {
        params["temperature"] = .string(String(temperature))
        params["times"] = .string("15")
      }
      return try await client.controls.air(params, vin: vehicle.vin, allowUnverified: true)
    }
  }

  func tailgate(_ vehicle: VehicleItem, mode: String) async {
    let title = mode == "open" ? "开启尾门" : "关闭尾门"
    await submit(title: title, action: "tailgate", vin: vehicle.vin) { client in
      try await client.controlTailgate(mode: mode, vin: vehicle.vin, allowUnverified: true)
    }
  }

  func seatHeating(_ vehicle: VehicleItem, level: Int) async {
    let title = level == 0 ? "关闭主驾加热" : "主驾加热 \(level) 档"
    await submit(title: title, action: "seat", vin: vehicle.vin) { client in
      try await client.controls.seat(
        ["mSeatHeating": .string(String(level))],
        vin: vehicle.vin,
        allowUnverified: true
      )
    }
  }

  func sunroofClose(_ vehicle: VehicleItem) async {
    await submit(title: "关闭天窗", action: "sunroof", vin: vehicle.vin) { client in
      try await client.submitUnverified(
        action: "sunroof",
        params: ["skylightType": .string("0"), "controlType": .string("0")],
        vin: vehicle.vin,
        allowUnverified: true
      )
    }
  }

  private func submit(
    title: String,
    action: String,
    vin: String,
    operation: @escaping (CheryClient) async throws -> CommandTicket
  ) async {
    guard !commandInFlight else {
      errorMessage = "请等待上一条指令结束"
      return
    }
    commandInFlight = true
    defer { commandInFlight = false }
    clearNotice()
    do {
      guard let client else { throw CheryError.authentication }
      let ticket = try await operation(client)
      ticketVault.remove(matching: ticket)
      var record = CommandRecord(ticket: ticket, title: title, action: action)
      upsert(record)
      let result = try await client.waitForCommand(ticket)
      record.apply(result)
      upsert(record)
      message = "\(title)：\(record.displayStatus)"
      if !result.message.isEmpty { message += "（\(result.message)）" }
    } catch let error as CheryError {
      switch error {
      case .uncertain(let ticket), .timeout(let ticket):
        var record = CommandRecord(ticket: ticket, title: title, action: action)
        record.status = "unknown"
        record.message = error.description
        upsert(record)
        message = "\(title)结果待确认，已保存到命令中心；请勿重复发送"
      default:
        handle(error)
      }
    } catch {
      handle(error)
    }
  }

  // MARK: 命令中心

  func loadCommands() {
    guard let data = try? KeychainStore.load(service: .commands) else { return }
    commands = (try? JSONDecoder().decode([CommandRecord].self, from: data)) ?? []
  }

  func refreshPendingCommands() async {
    guard let client else { return }
    for record in commands where !record.isFinal {
      do {
        let result = try await client.commandResult(record.ticket)
        var updated = record
        updated.apply(result)
        upsert(updated)
      } catch let error as CheryError {
        if case .authentication = error { break }
        break
      } catch {
        break
      }
    }
  }

  func clearCommands() {
    commands = []
    try? KeychainStore.delete(service: .commands)
  }

  private func upsert(_ record: CommandRecord) {
    if let index = commands.firstIndex(where: { $0.id == record.id }) {
      commands[index] = record
    } else {
      commands.insert(record, at: 0)
    }
    saveCommands()
  }

  private func saveCommands() {
    guard let data = try? JSONEncoder().encode(commands) else { return }
    try? KeychainStore.save(data, service: .commands)
  }

  // MARK: 内部工具

  private func makeClient() throws -> CheryClient {
    let config = try Config.bundled()
    let vault = ticketVault
    return try CheryClient(config: config, timeout: 30) { ticket in
      vault.add(ticket)
    }
  }

  private func ensureClient() throws -> CheryClient {
    if let client { return client }
    let instance = try makeClient()
    client = instance
    return instance
  }

  private func persistSession() async throws {
    guard let client else { return }
    let session = await client.exportSession()
    let data = try JSONEncoder().encode(session)
    try KeychainStore.save(data, service: .session)
  }

  private func buildCapability(vehicle: VehicleItem, permissions: JSON) -> CapabilityView {
    let profile = try? VehicleCapabilities.profile(vehicle.raw, protocolName: "chery", permissions: permissions)
    let powertrain = profile?["powertrain"].text
    let controls: [CapabilityItem]
    if vehicle.protocolName == "stsp" {
      let view = VehicleCapabilities.stspControls(permissions)
      controls = Self.capabilitySpecs.map { spec in
        let raw = view["controls"][spec.key]
        return CapabilityItem(
          key: spec.key,
          title: spec.title,
          sdkSupported: triBool(raw["sdk_supported"]) ?? false,
          serviceListed: triBool(raw["service_listed"]),
          note: capabilityNote(triBool(raw["service_listed"]))
        )
      }
    } else {
      controls = Self.capabilitySpecs.map { spec in
        CapabilityItem(
          key: spec.key,
          title: spec.title,
          sdkSupported: true,
          serviceListed: nil,
          note: "按 \(vehicle.protocolLabel) 协议映射，执行条件待确认"
        )
      }
    }
    return CapabilityView(
      platform: vehicle.protocolName,
      powertrain: powertrain?.isEmpty == false ? powertrain! : "未知",
      supportsRemote: profile.flatMap { triBool($0["supports_remote_control"]) },
      controls: controls
    )
  }

  private func capabilityNote(_ value: Bool?) -> String {
    switch value {
    case .some(true): return "功能清单已列出"
    case .some(false): return "功能清单未列出"
    case .none: return "待确认"
    }
  }

  private func makeSnapshot(from state: JSON, platform: String) -> CarSnapshot {
    var result = CarSnapshot()
    result.online = state.object != nil
    result.updatedAt = Date()

    if let stamp = number(state["acquisitionTime"]) ?? number(state["uploadTime"]) {
      let date = stamp > 1_000_000_000_000
        ? Date(timeIntervalSince1970: stamp / 1000)
        : Date(timeIntervalSince1970: stamp)
      result.serverTimeText = Self.timeFormatter.string(from: date)
    }

    let total = number(state["mileageSurplus"])
    let electric = number(state["electricitymileage"])
    let battery = number(state["electricitySurplus"])
    let fuel = number(state["oilSurplus"])

    result.totalRange = intText(total)
    result.batteryPercent = battery
    result.batteryRange = intText(electric)
    result.fuelPercent = fuel
    if let total, let electric {
      result.fuelRange = intText(max(0, total - electric))
    }
    if let odometer = number(state["odometer"]) {
      result.odometer = intText(odometer)
    }
    if let lock = number(state["doorLock"]) {
      result.locked = lock == 0
    }
    if let trunk = number(state["trunkDoor"]) {
      result.tailgateClosed = trunk == 0
    }
    if let window = number(state["windowStatus"]) {
      result.windowClosed = window == 0
    }
    // 0 开 / 1 关 是奇瑞通用摘要口径，其他平台不强行解释。
    if platform != "stsp", let air = number(state["airState"]) {
      result.airOn = air == 0
    }
    return result
  }

  private func number(_ value: JSON) -> Double? {
    let number: Double
    switch value {
    case .number(let value):
      number = value
    case .string(let text):
      guard let parsed = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
      number = parsed
    default:
      return nil
    }
    guard number.isFinite, number >= 0 else { return nil }
    if [65535, 4294967295, 281474976710655].contains(number) { return nil }
    return number
  }

  private func intText(_ value: Double?) -> String {
    guard let value else { return "—" }
    return Self.intFormatter.string(from: NSNumber(value: value)) ?? "—"
  }

  private func readable(_ value: JSON, unit: String) -> String {
    let text = value.text
    return text.isEmpty ? "未知" : "\(text) \(unit)"
  }

  private func clearNotice() {
    message = ""
    errorMessage = ""
  }

  private func handle(_ error: Error) {
    errorMessage = describe(error)
  }

  private func describe(_ error: Error) -> String {
    guard let cheryError = error as? CheryError else {
      if let keychainError = error as? KeychainError {
        return "安全存储失败（\(keychainError)）"
      }
      return error.localizedDescription
    }
    switch cheryError {
    case .invalidInput: return "参数不符合协议要求"
    case .authentication: return "登录已过期，请重新登录"
    case .protocolError: return "服务返回格式异常"
    case .transport: return "网络连接失败，请检查网络"
    case .http(let code): return "服务异常（HTTP \(code)）"
    case .business(let code): return "服务拒绝（\(code)）"
    case .unsupported: return "当前车辆或协议不支持该操作"
    case .busy: return "正在处理上一项操作，请稍候"
    case .uncertain(let ticket):
      return ticket.seq.isEmpty
        ? "指令结果不确定，请核对车辆状态；不要重复发送"
        : "指令结果不确定，已保留记录；请勿重复发送"
    case .timeout: return "回执超时，已保留记录，请在命令中心查询"
    }
  }
}
