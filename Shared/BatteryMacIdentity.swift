import Foundation

enum BatteryMacIdentity {
    static let macDeviceDefaultsKey = "BatteryHub.stableMacDeviceID"
    static let phoneClientDefaultsKey = "BatteryHub.pairingClientID"
    static let legacyPairingAccount = "mac.local"
    static let legacyClientSequenceAccount = "mac.client-sequence"

    static func persistentUUID(defaults: UserDefaults = .standard, key: String) -> String {
        if let stored = defaults.string(forKey: key), let uuid = UUID(uuidString: stored) {
            return uuid.uuidString.lowercased()
        }
        let identifier = UUID().uuidString.lowercased()
        defaults.set(identifier, forKey: key)
        return identifier
    }

    nonisolated static func deviceID(for stableID: String) -> String { "mac.\(stableID.lowercased())" }
    nonisolated static func pairingAccount(for deviceID: String) -> String { "pairing.\(deviceID)" }
    nonisolated static func clientSequenceAccount(for clientID: String) -> String { "client-sequence.\(clientID.lowercased())" }
}
