import Foundation
import WidgetKit

nonisolated enum BatteryWidgetSnapshotStore {
    static let key = "batteryDevices"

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

    static func load() -> [BatteryDevice] {
        guard !appGroupID.isEmpty,
              let data = UserDefaults(suiteName: appGroupID)?.data(forKey: key),
              let devices = try? JSONDecoder().decode([BatteryDevice].self, from: data) else { return [] }
        return devices
    }
}
