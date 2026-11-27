import Foundation
import WatchConnectivity

nonisolated private final class WatchReplyBox: @unchecked Sendable {
    private let handler: ([String: Any]) -> Void

    init(_ handler: @escaping ([String: Any]) -> Void) { self.handler = handler }
    func send(devices: Data?) { handler(devices.map { ["devices": $0] } ?? [:]) }
}

@MainActor
final class PhoneWatchBridge: NSObject, WCSessionDelegate {
    private let store: BatteryStore
    private let onRefreshRequested: @MainActor () -> Void
    private let onWatchDeviceReceived: @MainActor (BatteryDevice) -> Void

    init(
        store: BatteryStore,
        onRefreshRequested: @escaping @MainActor () -> Void,
        onWatchDeviceReceived: @escaping @MainActor (BatteryDevice) -> Void
    ) {
        self.store = store
        self.onRefreshRequested = onRefreshRequested
        self.onWatchDeviceReceived = onWatchDeviceReceived
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func publish() {
        guard WCSession.default.activationState == .activated,
              WCSession.default.isPaired,
              WCSession.default.isWatchAppInstalled,
              let data = try? JSONEncoder().encode(store.devices) else { return }
        try? WCSession.default.updateApplicationContext(["devices": data])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        Task { @MainActor [weak self] in self?.publish() }
    }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) { }
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["watchDevice"] as? Data else { return }
        Task { @MainActor [weak self, data] in
            guard let device = try? JSONDecoder().decode(BatteryDevice.self, from: data),
                  device.id == "watch.local", device.kind == .watch else { return }
            self?.onWatchDeviceReceived(device)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard message["request"] as? String == "refresh" else {
            replyHandler(session.applicationContext)
            return
        }
        let reply = WatchReplyBox(replyHandler)
        let latestContext = session.applicationContext["devices"] as? Data
        let watchDeviceData = message["watchDevice"] as? Data
        Task { @MainActor [weak self, reply, latestContext, watchDeviceData] in
            guard let self else { reply.send(devices: latestContext); return }
            if let watchDeviceData,
               let watchDevice = try? JSONDecoder().decode(BatteryDevice.self, from: watchDeviceData),
               watchDevice.id == "watch.local", watchDevice.kind == .watch {
                onWatchDeviceReceived(watchDevice)
            }
            onRefreshRequested()
            reply.send(devices: try? JSONEncoder().encode(store.devices))
        }
    }
}
