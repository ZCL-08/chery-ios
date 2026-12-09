import Foundation
import Security
import CheryVehicleSDK

enum KeychainError: Error {
  case unexpectedStatus(OSStatus)
}

enum KeychainService: String {
  case session = "chery.session"
  case commands = "chery.commands"
}

enum KeychainStore {
  private static let account = "default"

  static func save(_ data: Data, service: KeychainService) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service.rawValue,
      kSecAttrAccount as String: account,
    ]
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    let addStatus = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
    if addStatus == errSecDuplicateItem {
      let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
      guard updateStatus == errSecSuccess else { throw KeychainError.unexpectedStatus(updateStatus) }
      return
    }
    guard addStatus == errSecSuccess else { throw KeychainError.unexpectedStatus(addStatus) }
  }

  static func load(service: KeychainService) throws -> Data? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service.rawValue,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
    return item as? Data
  }

  static func delete(service: KeychainService) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service.rawValue,
      kSecAttrAccount as String: account,
    ]
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw KeychainError.unexpectedStatus(status)
    }
  }
}

/// SDK 在发出控制请求前回调的占位票据。这里只做内存暂存，真实票据仍由 CarStore 持久化。
final class TicketVault: @unchecked Sendable {
  private let lock = NSLock()
  private var placeholders: [CommandTicket] = []

  func add(_ ticket: CommandTicket) {
    lock.lock()
    defer { lock.unlock() }
    placeholders.append(ticket)
  }

  func remove(matching ticket: CommandTicket) {
    lock.lock()
    defer { lock.unlock() }
    placeholders.removeAll { $0.vin == ticket.vin && $0.action == ticket.action }
  }

  func removeAll() {
    lock.lock()
    defer { lock.unlock() }
    placeholders.removeAll()
  }
}
