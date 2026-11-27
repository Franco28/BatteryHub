import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class PhoneModel {
    let battery: PhoneBatteryMonitor
    private(set) var phoneBatteryDevice: BatteryDevice
    let store = BatteryStore()
    let history = BatteryHistoryStore()
    let discovery = MacDiscovery()
    let alerts = BatteryAlerts()
    private let pairingClientID: String
    private(set) var bridge: PhoneWatchBridge?
    private(set) var isConnecting = false
    var pairingCode = ""
    var pairingStatus: String?
    @ObservationIgnored private var inventorySyncTask: Task<Void, Never>?
    @ObservationIgnored private var lastInventorySyncAt: [String: Date] = [:]

    init() {
        let battery = PhoneBatteryMonitor()
        self.battery = battery
        phoneBatteryDevice = battery.device
        pairingClientID = BatteryMacIdentity.persistentUUID(key: BatteryMacIdentity.phoneClientDefaultsKey)
        bridge = nil
        bridge = PhoneWatchBridge(
            store: store,
            onRefreshRequested: { [weak self] in
                guard let self else { return }
                battery.refresh()
                phoneBatteryDevice = battery.device
                saveCurrent()
            },
            onWatchDeviceReceived: { [weak self] device in self?.acceptWatchDevice(device) }
        )
        BatteryWidgetSnapshotStore.save(store.devices)
    }

    func refresh() {
        battery.refresh()
        phoneBatteryDevice = battery.device
        saveCurrent()
    }

    func saveCurrent() {
        store.upsert(phoneBatteryDevice)
        history.record(store.devices)
        BatteryWidgetSnapshotStore.save(store.devices)
        alerts.inspect(phoneBatteryDevice)
        bridge?.publish()
        scheduleKnownMacSync()
    }

    private func acceptWatchDevice(_ device: BatteryDevice) {
        guard device.id == "watch.local", device.kind == .watch else { return }
        store.upsert(device)
        history.record(store.devices)
        BatteryWidgetSnapshotStore.save(store.devices)
        alerts.inspect(device)
        bridge?.publish()
        scheduleKnownMacSync()
    }

    func connect(to mac: DiscoveredMac) async {
        guard !isConnecting else { return }
        isConnecting = true
        defer { isConnecting = false }

        let keychainService = "franco28.BatteryHub"
        let code = pairingCode.isEmpty ? savedPairingCode(for: mac) : pairingCode
        guard let code, !code.isEmpty else {
            pairingStatus = "Pegá la clave que muestra BatteryHub en la Mac."
            return
        }

        do {
            let legacyKeychainService = "franco28.BatteryHub"
            let isMigratingLegacyPairing = store.devices.contains(where: { $0.id == "mac.local" && $0.name == mac.name })
                && BatteryKeychain.read(service: legacyKeychainService, account: BatteryMacIdentity.legacyPairingAccount) == code
            let device = try await MacBatteryClient.read(
                from: mac.endpoint,
                pairingCode: code,
                expectedDeviceID: mac.deviceID,
                clientID: pairingClientID
            )
            let account = device.id == "mac.local"
                ? BatteryMacIdentity.legacyPairingAccount
                : BatteryMacIdentity.pairingAccount(for: device.id)
            guard BatteryKeychain.write(code, service: keychainService, account: account) else {
                pairingStatus = "La lectura llegó, pero no se pudo guardar la clave de pareo en Keychain."
                return
            }
            if device.id != "mac.local", isMigratingLegacyPairing {
                BatteryKeychain.remove(service: keychainService, account: BatteryMacIdentity.legacyPairingAccount)
                if store.devices.contains(where: { $0.id == "mac.local" && $0.name == device.name }) {
                    store.remove(id: "mac.local")
                }
            }
            store.upsert(device)
            history.record(store.devices)
            BatteryWidgetSnapshotStore.save(store.devices)
            alerts.inspect(device)
            pairingCode = ""
            pairingStatus = "Lectura recibida de \(device.name)."
            if mac.deviceID != nil {
                do {
                    let count = try await MacBatteryClient.syncDevices(
                        inventorySnapshot,
                        to: mac,
                        pairingCode: code,
                        clientID: pairingClientID
                    )
                    lastInventorySyncAt[mac.id] = .now
                    pairingStatus = "\(device.name): lectura recibida y \(count) dispositivos sincronizados."
                } catch {
                    pairingStatus = "Lectura recibida de \(device.name); no se pudo sincronizar el inventario: \(error.localizedDescription)"
                }
            }
            bridge?.publish()
        } catch {
            pairingStatus = error.localizedDescription
        }
    }

    func hasSavedPairing(for mac: DiscoveredMac) -> Bool {
        savedPairingCode(for: mac) != nil
    }

    func synchronizeKnownMacs() async {
        for mac in discovery.devices where mac.deviceID != nil && hasSavedPairing(for: mac) {
            if let lastSync = lastInventorySyncAt[mac.id], Date.now.timeIntervalSince(lastSync) < 60 { continue }
            await syncInventory(to: mac, automatic: true)
        }
    }

    func syncInventory(to mac: DiscoveredMac, automatic: Bool = false) async {
        guard !isConnecting else { return }
        guard mac.deviceID != nil else {
            guard !automatic else { return }
            pairingStatus = "Actualizá BatteryHub en la Mac para habilitar la sincronización de dispositivos."
            return
        }
        guard let code = savedPairingCode(for: mac) else {
            guard !automatic else { return }
            pairingStatus = "Primero emparejá esta Mac con su clave."
            return
        }
        isConnecting = true
        defer { isConnecting = false }
        do {
            let count = try await MacBatteryClient.syncDevices(
                inventorySnapshot,
                to: mac,
                pairingCode: code,
                clientID: pairingClientID
            )
            lastInventorySyncAt[mac.id] = .now
            if !automatic { pairingStatus = "Inventario actualizado en \(mac.name): \(count) dispositivos." }
        } catch {
            if !automatic { pairingStatus = error.localizedDescription }
        }
    }

    private func savedPairingCode(for mac: DiscoveredMac) -> String? {
        if let deviceID = mac.deviceID,
           let code = BatteryKeychain.read(
            service: "franco28.BatteryHub",
            account: BatteryMacIdentity.pairingAccount(for: deviceID)
           ) {
            return code
        }
        guard store.devices.contains(where: { $0.id == "mac.local" && $0.name == mac.name }) else { return nil }
        return BatteryKeychain.read(service: "franco28.BatteryHub", account: BatteryMacIdentity.legacyPairingAccount)
    }

    private var inventorySnapshot: [BatteryDevice] {
        var devices = store.devices
        if let index = devices.firstIndex(where: { $0.id == phoneBatteryDevice.id }) { devices[index] = phoneBatteryDevice }
        else { devices.append(phoneBatteryDevice) }
        return devices.sorted { $0.id < $1.id }
    }

    private func scheduleKnownMacSync() {
        guard discovery.devices.contains(where: { $0.deviceID != nil && hasSavedPairing(for: $0) }) else { return }
        inventorySyncTask?.cancel()
        inventorySyncTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(2)) }
            catch { return }
            await self?.synchronizeKnownMacs()
        }
    }

    func remove(_ device: BatteryDevice) {
        store.remove(id: device.id)
        BatteryWidgetSnapshotStore.save(store.devices)
        if device.kind == .mac {
            let account = device.id == "mac.local"
                ? BatteryMacIdentity.legacyPairingAccount
                : BatteryMacIdentity.pairingAccount(for: device.id)
            BatteryKeychain.remove(service: "franco28.BatteryHub", account: account)
        }
        bridge?.publish()
    }
}
