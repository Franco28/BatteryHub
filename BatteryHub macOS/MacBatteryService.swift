import CryptoKit
import Foundation
@preconcurrency import Network
import Observation

@MainActor
@Observable
final class MacBatteryService {
    private(set) var isEnabled = false
    private(set) var errorMessage: String?
    private(set) var pairingCode: String
    private(set) var keyIsPersistent: Bool
    private let monitor: MacBatteryMonitor
    @ObservationIgnored private var key: SymmetricKey
    @ObservationIgnored private var listener: NWListener?
    @ObservationIgnored private let queue = DispatchQueue(label: "BatteryHub.local-service", qos: .utility)
    @ObservationIgnored private var replayWindow = BatteryReplayWindow()

    init(monitor: MacBatteryMonitor) {
        self.monitor = monitor
        let serviceName = "franco28.BatteryHub.macOS"
        if let existing = BatteryKeychain.read(service: serviceName, account: "local-pairing"),
           let decoded = try? BatteryWire.key(fromBase64: existing) {
            pairingCode = existing
            key = decoded
            keyIsPersistent = true
        } else {
            let generated = BatteryWire.newKey()
            pairingCode = generated.text
            key = generated.key
            keyIsPersistent = BatteryKeychain.write(generated.text, service: serviceName, account: "local-pairing")
        }
        if UserDefaults.standard.bool(forKey: "localBatterySharingEnabled") { start() }
    }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "localBatterySharingEnabled")
        if enabled { start() } else { stop() }
    }

    private func start() {
        guard listener == nil else { return }
        guard keyIsPersistent else {
            errorMessage = "No se pudo guardar la clave de pareo en Keychain; no se inició el servicio."
            return
        }
        do {
            let newListener = try NWListener(using: .tcp)
            newListener.newConnectionLimit = 8
            newListener.service = NWListener.Service(
                name: Host.current().localizedName ?? "BatteryHub Mac",
                type: "_batteryhub._tcp",
                domain: nil,
                txtRecord: NWTXTRecord(["device-id": monitor.deviceID])
            )
            newListener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in self?.accept(connection) }
            }
            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    if case .failed(let error) = state {
                        self?.errorMessage = error.localizedDescription
                        self?.isEnabled = false
                        self?.listener = nil
                        UserDefaults.standard.set(false, forKey: "localBatterySharingEnabled")
                    }
                }
            }
            newListener.start(queue: queue)
            listener = newListener
            isEnabled = true
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            isEnabled = false
        }
    }

    private func stop() {
        listener?.cancel()
        listener = nil
        isEnabled = false
    }

    func rotatePairingCode() {
        let generated = BatteryWire.newKey()
        guard BatteryKeychain.write(generated.text, service: "franco28.BatteryHub.macOS", account: "local-pairing") else {
            errorMessage = "No se pudo guardar la nueva clave en Keychain. La clave anterior sigue activa."
            return
        }
        pairingCode = generated.text
        key = generated.key
        keyIsPersistent = true
        errorMessage = nil
    }

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 8) { connection.cancel() }
        read(connection, buffer: BatteryFrameBuffer())
    }

    private func read(_ connection: NWConnection, buffer: BatteryFrameBuffer) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, complete, error in
            do {
                var nextBuffer = buffer
                if let data, let message = try nextBuffer.append(data) {
                    Task { @MainActor in self?.respond(message, on: connection) }
                } else if complete || error != nil {
                    connection.cancel()
                } else {
                    Task { @MainActor in self?.read(connection, buffer: nextBuffer) }
                }
            } catch {
                connection.cancel()
            }
        }
    }

    private func respond(_ data: Data, on connection: NWConnection) {
        do {
            let request = try BatteryWire.open(BatteryReadRequest.self, from: data, using: key)
            let sequenceService = "franco28.BatteryHub.macOS"
            let sequenceAccount: String
            if let clientID = request.clientID {
                guard let uuid = UUID(uuidString: clientID) else { connection.cancel(); return }
                sequenceAccount = BatteryMacIdentity.clientSequenceAccount(for: uuid.uuidString)
            } else {
                sequenceAccount = "client-sequence"
            }
            let lastSequence = UInt64(BatteryKeychain.read(service: sequenceService, account: sequenceAccount) ?? "0") ?? 0
            guard request.sequence > lastSequence,
                  replayWindow.accept(request.nonce),
                  BatteryKeychain.write(String(request.sequence), service: sequenceService, account: sequenceAccount) else {
                connection.cancel()
                return
            }
            let response: BatteryReadResponse
            switch request.operation {
            case "readBattery" where request.devices == nil:
                monitor.refresh()
                response = BatteryReadResponse(requestID: request.requestID, nonce: request.nonce, device: monitor.device)
            case "syncDevices":
                guard let devices = request.devices,
                      let validated = try? BatteryWire.validatedDeviceSnapshot(
                        devices.filter { $0.id != monitor.deviceID },
                        excluding: monitor.deviceID
                      ) else {
                    connection.cancel()
                    return
                }
                BatteryWidgetSnapshotStore.saveRemoteDevices(validated)
                monitor.history.record(validated)
                monitor.refresh()
                response = BatteryReadResponse(requestID: request.requestID, nonce: request.nonce, device: nil, acceptedDeviceCount: validated.count)
            default:
                connection.cancel()
                return
            }
            var payload = try BatteryWire.seal(response, using: key)
            payload.append(10)
            connection.send(content: payload, completion: .contentProcessed { _ in connection.cancel() })
        } catch {
            connection.cancel()
        }
    }
}
