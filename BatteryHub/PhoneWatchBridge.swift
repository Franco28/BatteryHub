import Foundation
import WatchConnectivity

nonisolated private final class WatchDevicesContextCache: @unchecked Sendable {
    private let lock = NSLock()
    private var devicesData: Data?

    func replace(with data: Data?) {
        lock.lock()
        devicesData = data
        lock.unlock()
    }

    func replyContext() -> [String: Any] {
        lock.lock()
        defer { lock.unlock() }
        guard let devicesData else { return [:] }
        return ["devices": devicesData]
    }
}

@MainActor
final class PhoneWatchBridge: NSObject, WCSessionDelegate {
    nonisolated private let contextCache = WatchDevicesContextCache()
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
        contextCache.replace(with: try? JSONEncoder().encode(store.devices))
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func publish() {
        guard let data = try? JSONEncoder().encode(store.devices) else {
            contextCache.replace(with: nil)
            return
        }
        contextCache.replace(with: data)
        guard WCSession.default.activationState == .activated,
              WCSession.default.isPaired,
              WCSession.default.isWatchAppInstalled else { return }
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
            replyHandler(contextCache.replyContext())
            return
        }
        // Return the last iPhone inventory published by this app. The reply
        // handler stays on the callback while the cache is safe to read here.
        replyHandler(contextCache.replyContext())
        let watchDeviceData = message["watchDevice"] as? Data
        Task { @MainActor [weak self, watchDeviceData] in
            guard let self else { return }
            if let watchDeviceData,
               let watchDevice = try? JSONDecoder().decode(BatteryDevice.self, from: watchDeviceData),
               watchDevice.id == "watch.local", watchDevice.kind == .watch {
                onWatchDeviceReceived(watchDevice)
            }
            onRefreshRequested()
        }
    }
}
