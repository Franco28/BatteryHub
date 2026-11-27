import Foundation
import UserNotifications

@MainActor
@Observable
final class BatteryAlerts {
    private let defaults = UserDefaults.standard
    private let center = UNUserNotificationCenter.current()
    private(set) var isEnabled: Bool
    private(set) var permissionText: String?
    private(set) var thresholds: [String: Int]

    init() {
        isEnabled = defaults.bool(forKey: "batteryAlertsEnabled")
        thresholds = defaults.dictionary(forKey: "batteryThresholds") as? [String: Int] ?? [:]
    }

    func setEnabled(_ enabled: Bool) async {
        if enabled {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                isEnabled = granted
                permissionText = granted ? nil : "El permiso de notificaciones está desactivado en Configuración."
            } catch {
                isEnabled = false
                permissionText = error.localizedDescription
            }
        } else {
            isEnabled = false
        }
        defaults.set(isEnabled, forKey: "batteryAlertsEnabled")
    }

    func threshold(for deviceID: String) -> Int { thresholds[deviceID] ?? 20 }
    func setThreshold(_ value: Int, for deviceID: String) {
        thresholds[deviceID] = min(90, max(5, value))
        defaults.set(thresholds, forKey: "batteryThresholds")
    }

    func inspect(_ device: BatteryDevice) {
        guard isEnabled, let level = device.level else { return }
        let key = "batteryAlert.\(device.id)."
        var state = BatteryAlertState(
            lowSent: defaults.bool(forKey: key + "low"),
            criticalSent: defaults.bool(forKey: key + "critical"),
            fullSent: defaults.bool(forKey: key + "full")
        )
        let events = BatteryAlertPolicy.evaluate(level: level, condition: device.condition, threshold: threshold(for: device.id), state: &state)
        defaults.set(state.lowSent, forKey: key + "low")
        defaults.set(state.criticalSent, forKey: key + "critical")
        defaults.set(state.fullSent, forKey: key + "full")

        for event in events {
            switch event {
            case .low:
                notify(id: key + "low", title: "Batería baja", body: "\(device.name) tiene \(level)% de batería.")
            case .critical:
                notify(id: key + "critical", title: "Batería crítica", body: "\(device.name) tiene \(level)% de batería.")
            case .full:
                notify(id: key + "full", title: "Carga completa", body: "\(device.name) terminó de cargar.")
            }
        }
    }

    private func notify(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }
}
