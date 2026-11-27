import Foundation

enum BatteryDeviceKind: String, Codable, CaseIterable, Identifiable {
    case iphone, mac, watch, airpods, accessory
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .iphone: "iphone"
        case .mac: "laptopcomputer"
        case .watch: "applewatch"
        case .airpods: "airpodspro"
        case .accessory: "battery.100percent"
        }
    }
}

enum BatteryCondition: String, Codable {
    case charging, discharging, full, pluggedIn, notAvailable, unknown
    var title: String {
        switch self {
        case .charging: String(localized: "Cargando")
        case .discharging: String(localized: "Descargando")
        case .full: String(localized: "Carga completa")
        case .pluggedIn: String(localized: "Conectado a alimentación")
        case .notAvailable: String(localized: "No disponible")
        case .unknown: String(localized: "Sin información")
        }
    }
}

enum BatteryAvailability: String, Codable {
    case available, offline, stale, unsupported
}

struct BatteryDevice: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var kind: BatteryDeviceKind
    var model: String?
    var level: Int?
    var condition: BatteryCondition
    var availability: BatteryAvailability
    var lastReadAt: Date?
    var lastContactAt: Date?
    var source: String
    var capabilities: [String]

    static func local(id: String, name: String, kind: BatteryDeviceKind, level: Int?, condition: BatteryCondition, source: String) -> Self {
        let validatedLevel = level.flatMap { (0...100).contains($0) ? $0 : nil }
        return .init(id: id, name: name, kind: kind, model: nil, level: validatedLevel, condition: condition, availability: validatedLevel == nil ? .unsupported : .available, lastReadAt: validatedLevel == nil ? nil : .now, lastContactAt: .now, source: source, capabilities: ["batteryLevel", "chargingState"])
    }

    var isStale: Bool { guard let lastReadAt else { return false }; return Date().timeIntervalSince(lastReadAt) > 15 * 60 }
    var percentageText: String { level.map { "\($0)%" } ?? "—" }
}

struct BatterySnapshot: Codable, Sendable {
    var version: Int = 1
    var requestID: UUID
    var device: BatteryDevice
    var nonce: String?
    var authenticator: String?
}
