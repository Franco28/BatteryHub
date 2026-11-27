import Foundation
import UIKit

@MainActor
@Observable
final class PhoneBatteryMonitor {
    private(set) var device: BatteryDevice

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        device = .local(id: "iphone.local", name: UIDevice.current.name, kind: .iphone, level: Self.readLevel(), condition: Self.readCondition(), source: "UIDevice")
    }

    func refresh() {
        let level = Self.readLevel()
        device = .local(id: device.id, name: UIDevice.current.name, kind: .iphone, level: level, condition: Self.readCondition(), source: "UIDevice")
    }

    private static func readLevel() -> Int? {
        let value = UIDevice.current.batteryLevel
        guard value >= 0 else { return nil }
        return Int((value * 100).rounded())
    }

    private static func readCondition() -> BatteryCondition {
        switch UIDevice.current.batteryState {
        case .charging: .charging
        case .full: .full
        case .unplugged: .discharging
        case .unknown: .unknown
        @unknown default: .unknown
        }
    }
}
