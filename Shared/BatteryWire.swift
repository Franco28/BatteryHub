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
}

nonisolated struct BatteryReadResponse: Codable, Sendable {
    let requestID: UUID
    let nonce: UUID
    let device: BatteryDevice
}

nonisolated enum BatteryWireError: Error {
    case invalidKey
    case unsupportedVersion
    case authenticationFailed
    case frameTooLarge
    case malformedFrame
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
