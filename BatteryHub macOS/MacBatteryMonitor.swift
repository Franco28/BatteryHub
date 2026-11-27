import Foundation
import IOKit.ps
import Observation

@MainActor
@Observable
final class MacBatteryMonitor {
    let deviceID: String
    let history = BatteryHistoryStore()
    private(set) var device: BatteryDevice
    @ObservationIgnored nonisolated(unsafe) private var notificationSource: CFRunLoopSource?

    init() {
        let stableID = BatteryMacIdentity.persistentUUID(key: BatteryMacIdentity.macDeviceDefaultsKey)
        deviceID = BatteryMacIdentity.deviceID(for: stableID)
        device = .local(id: deviceID, name: Host.current().localizedName ?? "Mac", kind: .mac, level: nil, condition: .unknown, source: "IOKit Power Sources")
        notificationSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<MacBatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in monitor.refresh() }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let notificationSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), notificationSource, .defaultMode)
        }
        refresh()
    }

    deinit {
        if let notificationSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), notificationSource, .defaultMode)
            CFRunLoopSourceInvalidate(notificationSource)
        }
    }

    func refresh() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else {
            device = .local(id: deviceID, name: Host.current().localizedName ?? "Mac", kind: .mac, level: nil, condition: .unknown, source: "IOKit Power Sources")
            history.record([device])
            BatteryWidgetSnapshotStore.saveMacSnapshot(local: device)
            return
        }

        let current = details[kIOPSCurrentCapacityKey] as? Int
        let maximum = details[kIOPSMaxCapacityKey] as? Int
        let level: Int? = if let current, let maximum, maximum > 0 { min(100, max(0, Int((Double(current) / Double(maximum) * 100).rounded()))) } else { nil }
        let charging = details[kIOPSIsChargingKey] as? Bool ?? false
        let stateText = details[kIOPSPowerSourceStateKey] as? String
        let condition: BatteryCondition
        if level == 100 { condition = .full }
        else if charging { condition = .charging }
        else if stateText == kIOPSACPowerValue { condition = .pluggedIn }
        else if level != nil { condition = .discharging }
        else { condition = .unknown }
        device = .local(id: deviceID, name: Host.current().localizedName ?? "Mac", kind: .mac, level: level, condition: condition, source: "IOKit Power Sources")
        history.record([device])
        BatteryWidgetSnapshotStore.saveMacSnapshot(local: device)
    }
}
