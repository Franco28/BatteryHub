import CryptoKit
import Foundation

nonisolated struct BatteryWireEnvelope: Codable, Sendable {
    let version: Int
    let combined: Data
}

nonisolated struct BatteryReadRequest: Codable, Sendable {
    let requestID: UUID
    let nonce: UUID
    let sequence: UInt64
    let operation: String
    let clientID: String?
    let devices: [BatteryDevice]?

    init(
        requestID: UUID,
        nonce: UUID,
        sequence: UInt64,
        operation: String,
        clientID: String? = nil,
        devices: [BatteryDevice]? = nil
    ) {
        self.requestID = requestID
        self.nonce = nonce
        self.sequence = sequence
        self.operation = operation
        self.clientID = clientID
        self.devices = devices
    }
}

nonisolated struct BatteryReadResponse: Codable, Sendable {
    let requestID: UUID
    let nonce: UUID
    let device: BatteryDevice?
    let acceptedDeviceCount: Int?

    init(requestID: UUID, nonce: UUID, device: BatteryDevice?, acceptedDeviceCount: Int? = nil) {
        self.requestID = requestID
        self.nonce = nonce
        self.device = device
        self.acceptedDeviceCount = acceptedDeviceCount
    }
}

nonisolated enum BatteryWireError: Error {
    case invalidKey
    case unsupportedVersion
    case authenticationFailed
    case frameTooLarge
    case malformedFrame
    case invalidDeviceSnapshot
}

/// Acumula un único frame TCP delimitado por LF; TCP no conserva límites de mensajes.
nonisolated struct BatteryFrameBuffer: Sendable {
    static let maximumPayloadSize = 65_536
    private var storage = Data()

    mutating func append(_ chunk: Data) throws -> Data? {
        guard chunk.count <= Self.maximumPayloadSize + 1 - storage.count else { throw BatteryWireError.frameTooLarge }
        storage.append(chunk)
        guard let newline = storage.firstIndex(of: 10) else {
            guard storage.count <= Self.maximumPayloadSize else { throw BatteryWireError.frameTooLarge }
            return nil
        }
        guard newline <= Self.maximumPayloadSize else { throw BatteryWireError.frameTooLarge }
        guard storage.index(after: newline) == storage.endIndex else { throw BatteryWireError.malformedFrame }
        return Data(storage[..<newline])
    }
}

nonisolated struct BatteryReplayWindow: Sendable {
    private var accepted: [UUID] = []
    private let capacity: Int

    init(capacity: Int = 256) { self.capacity = max(1, capacity) }

    mutating func accept(_ nonce: UUID) -> Bool {
        guard !accepted.contains(nonce) else { return false }
        accepted.append(nonce)
        if accepted.count > capacity { accepted.removeFirst(accepted.count - capacity) }
        return true
    }
}

nonisolated enum BatteryWire {
    static let version = 1
    private static let associatedData = Data("BatteryHub protocol v1".utf8)

    static func key(fromBase64 value: String) throws -> SymmetricKey {
        guard let data = Data(base64Encoded: value.trimmingCharacters(in: .whitespacesAndNewlines)), data.count == 32 else { throw BatteryWireError.invalidKey }
        return SymmetricKey(data: data)
    }

    static func validatedDeviceSnapshot(_ devices: [BatteryDevice], excluding localMacID: String) throws -> [BatteryDevice] {
        guard devices.count <= 64 else { throw BatteryWireError.frameTooLarge }
        var seen = Set<String>()
        for device in devices {
            guard device.id != localMacID, seen.insert(device.id).inserted else {
                throw BatteryWireError.invalidDeviceSnapshot
            }
            let identityMatchesKind: Bool
            switch device.kind {
            case .iphone: identityMatchesKind = device.id == "iphone.local"
            case .watch: identityMatchesKind = device.id == "watch.local"
            case .mac:
                let stableSuffix = device.id.hasPrefix("mac.") ? String(device.id.dropFirst(4)) : ""
                identityMatchesKind = device.id == "mac.local" || UUID(uuidString: stableSuffix) != nil
            case .airpods, .accessory: identityMatchesKind = false
            }
            guard identityMatchesKind,
                  device.level.map({ (0...100).contains($0) }) ?? true else {
                throw BatteryWireError.invalidDeviceSnapshot
            }
        }
        return devices
    }

    static func newKey() -> (text: String, key: SymmetricKey) {
        let key = SymmetricKey(size: .bits256)
        let text = key.withUnsafeBytes { Data($0).base64EncodedString() }
        return (text, key)
    }

    static func seal<T: Encodable>(_ value: T, using key: SymmetricKey) throws -> Data {
        let cleartext = try JSONEncoder().encode(value)
        let box = try AES.GCM.seal(cleartext, using: key, authenticating: associatedData)
        guard let combined = box.combined else { throw BatteryWireError.malformedFrame }
        let envelope = BatteryWireEnvelope(version: version, combined: combined)
        return try JSONEncoder().encode(envelope)
    }

    static func open<T: Decodable>(_ type: T.Type, from data: Data, using key: SymmetricKey) throws -> T {
        let envelope: BatteryWireEnvelope
        do { envelope = try JSONDecoder().decode(BatteryWireEnvelope.self, from: data) }
        catch { throw BatteryWireError.authenticationFailed }
        guard envelope.version == version else { throw BatteryWireError.unsupportedVersion }
        guard let box = try? AES.GCM.SealedBox(combined: envelope.combined),
              let plaintext = try? AES.GCM.open(box, using: key, authenticating: associatedData),
              let value = try? JSONDecoder().decode(type, from: plaintext) else { throw BatteryWireError.authenticationFailed }
        return value
    }
}
