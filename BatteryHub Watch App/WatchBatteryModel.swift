import Foundation
import Observation
import WatchKit
import WatchConnectivity

@MainActor
@Observable
final class WatchBatteryModel: NSObject, WCSessionDelegate {
    private(set) var devices: [BatteryDevice] = []
    private(set) var isRefreshing = false
    let history = BatteryHistoryStore()

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
            accept(WCSession.default.receivedApplicationContext)
        }
        refreshLocalWatch()
    }

    func refresh() {
        isRefreshing = true
        refreshLocalWatch()
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              WCSession.default.isReachable else {
            isRefreshing = false
            return
        }
        WCSession.default.sendMessage(["request": "refresh"], replyHandler: { [weak self] reply in
            Task { @MainActor in
                self?.accept(reply)
                self?.isRefreshing = false
            }
        }, errorHandler: { [weak self] _ in
            Task { @MainActor in self?.isRefreshing = false }
        })
    }

    private func refreshLocalWatch() {
        let watch = WKInterfaceDevice.current()
        watch.isBatteryMonitoringEnabled = true
        let fraction = watch.batteryLevel
        let level = fraction >= 0 ? Int((fraction * 100).rounded()) : nil
        let state: BatteryCondition
        switch watch.batteryState {
        case .charging: state = .charging
        case .full: state = .full
        case .unplugged: state = .discharging
        case .unknown: state = .unknown
        @unknown default: state = .unknown
        }
        let battery = BatteryDevice.local(id: "watch.local", name: "Apple Watch", kind: .watch, level: level, condition: state, source: "WKInterfaceDevice")
        if let index = devices.firstIndex(where: { $0.id == battery.id }) { devices[index] = battery }
        else { devices.append(battery) }
        persistForWidgets()
        publishWatchReading(battery)
    }

    private func publishWatchReading(_ device: BatteryDevice) {
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              let data = try? JSONEncoder().encode(device) else { return }
        try? WCSession.default.updateApplicationContext(["watchDevice": data])
    }

    private func accept(_ dictionary: [String: Any]) {
        guard let data = dictionary["devices"] as? Data,
              let received = try? JSONDecoder().decode([BatteryDevice].self, from: data) else { return }
        merge(received)
    }

    private func merge(_ received: [BatteryDevice]) {
        let localWatch = devices.first { $0.id == "watch.local" }
        devices = received.filter { $0.id != "watch.local" }
        if let localWatch { devices.append(localWatch) }
        persistForWidgets()
    }

    private func persistForWidgets() {
        history.record(devices)
        BatteryWidgetSnapshotStore.save(devices)
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        Task { @MainActor [weak self] in
            guard let device = self?.devices.first(where: { $0.id == "watch.local" }) else { return }
            self?.publishWatchReading(device)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["devices"] as? Data,
              let received = try? JSONDecoder().decode([BatteryDevice].self, from: data) else { return }
        Task { @MainActor in self.merge(received) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        replyHandler(session.receivedApplicationContext)
    }
}
