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

    private enum CodingKeys: String, CodingKey {
        case id, name, kind, model, level, condition, availability, lastReadAt, lastContactAt, source, capabilities
    }

    init(
        id: String,
        name: String,
        kind: BatteryDeviceKind,
        model: String?,
        level: Int?,
        condition: BatteryCondition,
        availability: BatteryAvailability,
        lastReadAt: Date?,
        lastContactAt: Date?,
        source: String,
        capabilities: [String]
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.model = model
        self.level = level
        self.condition = condition
        self.availability = availability
        self.lastReadAt = lastReadAt
        self.lastContactAt = lastContactAt
        self.source = source
        self.capabilities = capabilities
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let id = try values.decode(String.self, forKey: .id)
        let name = try values.decode(String.self, forKey: .name)
        let level = try values.decodeIfPresent(Int.self, forKey: .level)
        let source = try values.decode(String.self, forKey: .source)

        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath,
                debugDescription: "Battery device identity and source must not be empty."
            ))
        }
        guard level.map({ (0...100).contains($0) }) ?? true else {
            throw DecodingError.dataCorruptedError(forKey: .level, in: values, debugDescription: "Battery level must be between 0 and 100, or absent.")
        }

        self.id = id
        self.name = name
        self.kind = try values.decode(BatteryDeviceKind.self, forKey: .kind)
        self.model = try values.decodeIfPresent(String.self, forKey: .model)
        self.level = level
        self.condition = try values.decode(BatteryCondition.self, forKey: .condition)
        self.availability = try values.decode(BatteryAvailability.self, forKey: .availability)
        self.lastReadAt = try values.decodeIfPresent(Date.self, forKey: .lastReadAt)
        self.lastContactAt = try values.decodeIfPresent(Date.self, forKey: .lastContactAt)
        self.source = source
        self.capabilities = try values.decode([String].self, forKey: .capabilities)
    }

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
