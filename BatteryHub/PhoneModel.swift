import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class PhoneModel {
    let battery = PhoneBatteryMonitor()
    let store = BatteryStore()
    let discovery = MacDiscovery()
    let alerts = BatteryAlerts()
    private(set) var bridge: PhoneWatchBridge?
    private(set) var isConnecting = false
    var pairingCode = ""
    var pairingStatus: String?

    init() {
        bridge = nil
        bridge = PhoneWatchBridge(
            store: store,
            onRefreshRequested: { [weak self] in
                guard let self else { return }
                battery.refresh()
                saveCurrent()
            },
            onWatchDeviceReceived: { [weak self] device in self?.acceptWatchDevice(device) }
        )
        BatteryWidgetSnapshotStore.save(store.devices)
    }

    func refresh() {
        battery.refresh()
        saveCurrent()
    }

    func saveCurrent() {
        store.upsert(battery.device)
        BatteryWidgetSnapshotStore.save(store.devices)
        alerts.inspect(battery.device)
        bridge?.publish()
    }

    private func acceptWatchDevice(_ device: BatteryDevice) {
        guard device.id == "watch.local", device.kind == .watch else { return }
        store.upsert(device)
        BatteryWidgetSnapshotStore.save(store.devices)
        alerts.inspect(device)
        bridge?.publish()
    }

    func connect(to mac: DiscoveredMac) async {
        guard !isConnecting else { return }
        isConnecting = true
        defer { isConnecting = false }

        let account = "mac.local"
        let keychainService = "franco28.BatteryHub"
        let code = pairingCode.isEmpty ? BatteryKeychain.read(service: keychainService, account: account) : pairingCode
        guard let code, !code.isEmpty else {
            pairingStatus = "Pegá la clave que muestra BatteryHub en la Mac."
            return
        }

        do {
            let device = try await MacBatteryClient.read(from: mac.endpoint, pairingCode: code)
            guard BatteryKeychain.write(code, service: keychainService, account: account) else {
                pairingStatus = "La lectura llegó, pero no se pudo guardar la clave de pareo en Keychain."
                return
            }
            store.upsert(device)
            BatteryWidgetSnapshotStore.save(store.devices)
            alerts.inspect(device)
            pairingCode = ""
            pairingStatus = "Lectura recibida de \(device.name)."
            bridge?.publish()
        } catch {
            pairingStatus = error.localizedDescription
        }
    }

    var hasSavedPairing: Bool {
        BatteryKeychain.read(service: "franco28.BatteryHub", account: "mac.local") != nil
    }

    func remove(_ device: BatteryDevice) {
        store.remove(id: device.id)
        BatteryWidgetSnapshotStore.save(store.devices)
        if device.kind == .mac {
            BatteryKeychain.remove(service: "franco28.BatteryHub", account: "mac.local")
        }
        bridge?.publish()
    }
}
