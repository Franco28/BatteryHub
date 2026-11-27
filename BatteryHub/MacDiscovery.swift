import CryptoKit
import Foundation
@preconcurrency import Network
import Observation

struct DiscoveredMac: Identifiable {
    let name: String
    let endpoint: NWEndpoint
    var id: String { name + endpoint.debugDescription }
}

@MainActor
@Observable
final class MacDiscovery {
    private(set) var devices: [DiscoveredMac] = []
    @ObservationIgnored private let browser: NWBrowser

    init() {
        browser = NWBrowser(for: .bonjour(type: "_batteryhub._tcp", domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let found = results.compactMap { result -> DiscoveredMac? in
                guard case let .service(name, _, _, _) = result.endpoint else { return nil }
                return DiscoveredMac(name: name, endpoint: result.endpoint)
            }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            Task { @MainActor in self?.devices = found }
        }
        browser.start(queue: .main)
    }
}

enum MacConnectionError: LocalizedError {
    case timeout
    case malformedResponse
    case mismatchedResponse
    var errorDescription: String? {
        switch self {
        case .timeout: "La Mac no respondió dentro del tiempo esperado."
        case .malformedResponse: "La respuesta de la Mac no tiene un formato válido."
        case .mismatchedResponse: "La respuesta no corresponde a esta solicitud."
        }
    }
}

@MainActor
enum MacBatteryClient {
    static func read(from endpoint: NWEndpoint, pairingCode: String) async throws -> BatteryDevice {
        let key = try BatteryWire.key(fromBase64: pairingCode)
        let sequenceService = "franco28.BatteryHub"
        let storedSequence = UInt64(BatteryKeychain.read(service: sequenceService, account: "mac.client-sequence") ?? "0") ?? 0
        let nextSequence = storedSequence + 1
        guard BatteryKeychain.write(String(nextSequence), service: sequenceService, account: "mac.client-sequence") else {
            throw MacConnectionError.malformedResponse
        }
        let request = BatteryReadRequest(requestID: UUID(), nonce: UUID(), sequence: nextSequence, operation: "readBattery")
        var frame = try BatteryWire.seal(request, using: key)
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
        completion: CompletionGate
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, complete, error in
            do {
                var nextBuffer = buffer
                if let data, let frame = try nextBuffer.append(data) {
                    let response = try BatteryWire.open(BatteryReadResponse.self, from: frame, using: key)
                    guard response.requestID == request.requestID,
                          response.nonce == request.nonce,
                          response.device.id == "mac.local",
                          response.device.kind == .mac else {
                        completion.finish(.failure(MacConnectionError.mismatchedResponse))
                        return
                    }
                    completion.finish(.success(response.device))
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

nonisolated private final class CompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var didFinish = false
    private let continuation: CheckedContinuation<BatteryDevice, Error>
    private let connection: NWConnection

    init(continuation: CheckedContinuation<BatteryDevice, Error>, connection: NWConnection) {
        self.continuation = continuation
        self.connection = connection
    }

    func finish(_ result: Result<BatteryDevice, Error>) {
        lock.lock()
        guard !didFinish else { lock.unlock(); return }
        didFinish = true
        lock.unlock()
        connection.cancel()
        continuation.resume(with: result)
    }
}
