import Foundation

@MainActor
@Observable
final class BatteryStore {
    private(set) var devices: [BatteryDevice]
    private let url: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = support.appendingPathComponent("BatteryHub", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("devices.json")
        devices = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([BatteryDevice].self, from: $0) } ?? []
    }

    func upsert(_ device: BatteryDevice) {
        if let index = devices.firstIndex(where: { $0.id == device.id }) { devices[index] = device }
        else { devices.append(device) }
        devices.sort(by: Self.deviceOrder)
        persist()
    }

    func replaceAll(_ newDevices: [BatteryDevice]) {
        devices = Array(Dictionary(newDevices.map { ($0.id, $0) }, uniquingKeysWith: { _, newest in newest }).values)
        devices.sort(by: Self.deviceOrder)
        persist()
    }

    func remove(id: String) { devices.removeAll { $0.id == id }; persist() }

    private static func deviceOrder(_ lhs: BatteryDevice, _ rhs: BatteryDevice) -> Bool {
        if lhs.kind != rhs.kind { return lhs.kind.rawValue < rhs.kind.rawValue }
        return lhs.id < rhs.id
    }

    private func persist() { if let data = try? JSONEncoder().encode(devices) { try? data.write(to: url, options: .atomic) } }
}
