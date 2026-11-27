import CryptoKit
import Foundation
@preconcurrency import Network
import Observation

struct DiscoveredMac: Identifiable {
    let name: String
    let endpoint: NWEndpoint
    let deviceID: String?
    nonisolated var id: String { deviceID ?? name + endpoint.debugDescription }
}

@MainActor
@Observable
final class MacDiscovery {
    private(set) var devices: [DiscoveredMac] = []
    @ObservationIgnored private let browser: NWBrowser

    init() {
        browser = NWBrowser(for: .bonjour(type: "_batteryhub._tcp", domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let foundByID = Dictionary(results.compactMap { result -> (String, DiscoveredMac)? in
                guard case let .service(name, _, _, _) = result.endpoint else { return nil }
                let advertisedID: String?
                if case let .bonjour(record) = result.metadata,
                   let uuid = record["device-id"].flatMap(UUID.init(uuidString:)) {
                    advertisedID = BatteryMacIdentity.deviceID(for: uuid.uuidString)
                } else {
                    advertisedID = nil
                }
                let mac = DiscoveredMac(name: name, endpoint: result.endpoint, deviceID: advertisedID)
                return (mac.id, mac)
            }, uniquingKeysWith: { existing, _ in existing })
            let found = foundByID.values.sorted {
                let comparison = $0.name.localizedCaseInsensitiveCompare($1.name)
                return comparison == .orderedSame ? $0.id < $1.id : comparison == .orderedAscending
            }
            Task { @MainActor in self?.devices = found }
        }
        browser.start(queue: .main)
    }
}

enum MacConnectionError: LocalizedError {
    case timeout
    case malformedResponse
    case mismatchedResponse
    case syncRejected
    case sequenceUnavailable
    var errorDescription: String? {
        switch self {
        case .timeout: "La Mac no respondió dentro del tiempo esperado."
        case .malformedResponse: "La respuesta de la Mac no tiene un formato válido."
        case .mismatchedResponse: "La respuesta no corresponde a esta solicitud."
        case .syncRejected: "La Mac no confirmó la sincronización del inventario."
        case .sequenceUnavailable: "No se pudo reservar el contador seguro de solicitudes."
        }
    }
}

@MainActor
enum MacBatteryClient {
    static func read(from endpoint: NWEndpoint, pairingCode: String, expectedDeviceID: String?, clientID: String) async throws -> BatteryDevice {
        let key = try BatteryWire.key(fromBase64: pairingCode)
        let request = try makeRequest(operation: "readBattery", clientID: clientID)
        let response = try await exchange(request, endpoint: endpoint, key: key)
        guard let device = response.device,
              device.kind == .mac,
              expectedDeviceID.map({ device.id == $0 }) ?? (device.id == "mac.local" || device.id.hasPrefix("mac.")) else {
            throw MacConnectionError.mismatchedResponse
        }
        return device
    }

    static func syncDevices(
        _ devices: [BatteryDevice],
        to mac: DiscoveredMac,
        pairingCode: String,
        clientID: String
    ) async throws -> Int {
        let key = try BatteryWire.key(fromBase64: pairingCode)
        let request = try makeRequest(operation: "syncDevices", clientID: clientID, devices: devices)
        let response = try await exchange(request, endpoint: mac.endpoint, key: key)
        let localMacID = mac.deviceID ?? "mac.local"
        let expectedCount = devices.filter { $0.id != localMacID }.count
        guard response.device == nil, let acceptedCount = response.acceptedDeviceCount, acceptedCount == expectedCount else {
            throw MacConnectionError.syncRejected
        }
        return acceptedCount
    }

    private static func makeRequest(operation: String, clientID: String, devices: [BatteryDevice]? = nil) throws -> BatteryReadRequest {
        let service = "franco28.BatteryHub"
        let storedSequence = UInt64(BatteryKeychain.read(service: service, account: BatteryMacIdentity.legacyClientSequenceAccount) ?? "0") ?? 0
        let nextSequence = storedSequence.addingReportingOverflow(1)
        guard !nextSequence.overflow else { throw MacConnectionError.sequenceUnavailable }
        let sequence = nextSequence.partialValue
        guard BatteryKeychain.write(String(sequence), service: service, account: BatteryMacIdentity.legacyClientSequenceAccount) else {
            throw MacConnectionError.sequenceUnavailable
        }
        return BatteryReadRequest(
            requestID: UUID(), nonce: UUID(), sequence: sequence,
            operation: operation, clientID: clientID, devices: devices
        )
    }

    private static func exchange(_ request: BatteryReadRequest, endpoint: NWEndpoint, key: SymmetricKey) async throws -> BatteryReadResponse {
        guard request.sequence > 0 else { throw MacConnectionError.malformedResponse }
        var frame = try BatteryWire.seal(request, using: key)
        guard frame.count <= BatteryFrameBuffer.maximumPayloadSize else { throw BatteryWireError.frameTooLarge }
        frame.append(10)
        return try await withCheckedThrowingContinuation { continuation in
            let connection = NWConnection(to: endpoint, using: .tcp)
            let finishOnce = CompletionGate(continuation: continuation, connection: connection)
            connection.stateUpdateHandler = { state in
                if case .failed(let error) = state { finishOnce.finish(.failure(error)) }
            }
            connection.start(queue: .main)
            connection.send(content: frame, completion: .contentProcessed { error in
                if let error { finishOnce.finish(.failure(error)); return }
                receiveResponse(from: connection, buffer: BatteryFrameBuffer(), key: key, request: request, completion: finishOnce)
            })
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { finishOnce.finish(.failure(MacConnectionError.timeout)) }
        }
    }

    private nonisolated static func receiveResponse(
        from connection: NWConnection,
        buffer: BatteryFrameBuffer,
        key: SymmetricKey,
        request: BatteryReadRequest,
        completion: CompletionGate<BatteryReadResponse>
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, complete, error in
            do {
                var nextBuffer = buffer
                if let data, let frame = try nextBuffer.append(data) {
                    let response = try BatteryWire.open(BatteryReadResponse.self, from: frame, using: key)
                    guard response.requestID == request.requestID, response.nonce == request.nonce else {
                        completion.finish(.failure(MacConnectionError.mismatchedResponse))
                        return
                    }
                    completion.finish(.success(response))
                } else if let error {
                    completion.finish(.failure(error))
                } else if complete {
                    completion.finish(.failure(MacConnectionError.malformedResponse))
                } else {
                    receiveResponse(from: connection, buffer: nextBuffer, key: key, request: request, completion: completion)
                }
            } catch {
                completion.finish(.failure(error))
            }
        }
    }
}

nonisolated private final class CompletionGate<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var didFinish = false
    private let continuation: CheckedContinuation<Value, Error>
    private let connection: NWConnection

    init(continuation: CheckedContinuation<Value, Error>, connection: NWConnection) {
        self.continuation = continuation
        self.connection = connection
    }

    func finish(_ result: Result<Value, Error>) {
        lock.lock()
        guard !didFinish else { lock.unlock(); return }
        didFinish = true
        lock.unlock()
        connection.cancel()
        continuation.resume(with: result)
    }
}
