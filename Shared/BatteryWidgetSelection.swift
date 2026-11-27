import Foundation

enum BatteryWidgetSelection {
    static func devices(from devices: [BatteryDevice], selectedID: String?, limit: Int) -> [BatteryDevice] {
        if let selectedID, let selected = devices.first(where: { $0.id == selectedID }) {
            return [selected]
        }
        return Array(devices.prefix(max(0, limit)))
    }
}
