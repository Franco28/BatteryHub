import Foundation
import WidgetKit

nonisolated enum BatteryWidgetSnapshotStore {
    static let key = "batteryDevices"
    static let remoteDevicesKey = "batteryRemoteDevices"
    static let remoteSyncDateKey = "batteryRemoteDevicesSyncedAt"
    static let remoteRetention: TimeInterval = 30 * 24 * 60 * 60

    static var appGroupID: String {
        #if os(watchOS)
        "group.franco28.BatteryHub.watch"
        #elseif os(iOS)
        "group.franco28.BatteryHub.ios"
        #elseif os(macOS)
        "group.franco28.BatteryHub.macOS"
        #else
        ""
        #endif
    }

    static func save(_ devices: [BatteryDevice]) {
        guard !appGroupID.isEmpty,
              let data = try? JSONEncoder().encode(devices),
              let defaults = UserDefaults(suiteName: appGroupID) else { return }
        defaults.set(data, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func saveRemoteDevices(_ devices: [BatteryDevice]) {
        guard !appGroupID.isEmpty,
              let data = try? JSONEncoder().encode(devices),
              let defaults = UserDefaults(suiteName: appGroupID) else { return }
        defaults.set(data, forKey: remoteDevicesKey)
        defaults.set(Date.now, forKey: remoteSyncDateKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func loadRemoteDevices() -> [BatteryDevice] {
        guard !appGroupID.isEmpty,
              let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: remoteDevicesKey),
              let devices = try? JSONDecoder().decode([BatteryDevice].self, from: data) else { return [] }
        if let syncDate = defaults.object(forKey: remoteSyncDateKey) as? Date,
           Date.now.timeIntervalSince(syncDate) > remoteRetention {
            defaults.removeObject(forKey: remoteDevicesKey)
            defaults.removeObject(forKey: remoteSyncDateKey)
            return []
        }
        return devices
    }

    static func saveMacSnapshot(local device: BatteryDevice) {
        let remote = loadRemoteDevices().filter { $0.id != device.id }
        save(remote + [device])
    }

    static func load() -> [BatteryDevice] {
        guard !appGroupID.isEmpty,
              let data = UserDefaults(suiteName: appGroupID)?.data(forKey: key),
              let devices = try? JSONDecoder().decode([BatteryDevice].self, from: data) else { return [] }
        #if os(macOS)
        let freshRemoteIDs = Set(loadRemoteDevices().map(\.id))
        return devices.filter { $0.kind == .mac || freshRemoteIDs.contains($0.id) }
        #else
        return devices
        #endif
    }
}
