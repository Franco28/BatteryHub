import Foundation
import Observation

private struct BatteryDeviceArchive: Codable {
    let version: Int
    let devices: [BatteryDevice]
}

@MainActor
@Observable
final class BatteryStore {
    private(set) var devices: [BatteryDevice]
    private(set) var persistenceNotice: String?

    @ObservationIgnored private let url: URL
    @ObservationIgnored private let backupURL: URL
    @ObservationIgnored private var mustQuarantine = false
    @ObservationIgnored private var showingRecoveryNotice = false

    init(storageURL: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        url = storageURL ?? support.appendingPathComponent("BatteryHub", isDirectory: true).appendingPathComponent("devices.json")
        backupURL = url.appendingPathExtension("backup")

        let loaded = Self.load(primary: url, backup: backupURL)
        devices = Self.ordered(loaded.devices)
        persistenceNotice = loaded.notice
        mustQuarantine = loaded.mustQuarantine
        showingRecoveryNotice = loaded.notice != nil
    }

    func upsert(_ device: BatteryDevice) {
        if let index = devices.firstIndex(where: { $0.id == device.id }) { devices[index] = device }
        else { devices.append(device) }
        devices = Self.ordered(devices)
        persist()
    }

    func replaceAll(_ newDevices: [BatteryDevice]) {
        devices = Self.ordered(Array(Dictionary(newDevices.map { ($0.id, $0) }, uniquingKeysWith: { _, newest in newest }).values))
        persist()
    }

    func remove(id: String) {
        devices.removeAll { $0.id == id }
        persist()
    }

    func dismissPersistenceNotice() {
        persistenceNotice = nil
        showingRecoveryNotice = false
    }

    private static func ordered(_ devices: [BatteryDevice]) -> [BatteryDevice] {
        devices.sorted {
            if $0.kind != $1.kind { return $0.kind.rawValue < $1.kind.rawValue }
            return $0.id < $1.id
        }
    }

    private static func load(primary: URL, backup: URL) -> (devices: [BatteryDevice], notice: String?, mustQuarantine: Bool) {
        if let data = try? Data(contentsOf: primary) {
            if let result = decode(data) {
                if result.invalidRecords > 0 {
                    return (result.devices, "Se recuperaron \(result.devices.count) dispositivos; algunos registros dañados se conservaron para revisión.", true)
                }
                return (result.devices, nil, false)
            }
        }

        if let data = try? Data(contentsOf: backup), let result = decode(data) {
            return (result.devices, "Se restauró la copia de seguridad de los dispositivos.", true)
        }

        guard FileManager.default.fileExists(atPath: primary.path) else { return ([], nil, false) }
        return ([], "No se pudo leer el archivo de dispositivos. Se conservará hasta poder repararlo.", true)
    }

    private static func decode(_ data: Data) -> (devices: [BatteryDevice], invalidRecords: Int)? {
        let decoder = JSONDecoder()
        if let archive = try? decoder.decode(BatteryDeviceArchive.self, from: data), archive.version == 1 {
            return (archive.devices, 0)
        }
        if let devices = try? decoder.decode([BatteryDevice].self, from: data) {
            return (devices, 0)
        }
        let root = try? JSONSerialization.jsonObject(with: data)
        let records: [Any]
        if let array = root as? [Any] {
            records = array
        } else if let archive = root as? [String: Any],
                  archive["version"] as? Int == 1,
                  let archivedDevices = archive["devices"] as? [Any] {
            records = archivedDevices
        } else {
            return nil
        }

        var recovered: [BatteryDevice] = []
        var invalidRecords = 0
        for record in records {
            guard JSONSerialization.isValidJSONObject(record),
                  let recordData = try? JSONSerialization.data(withJSONObject: record),
                  let device = try? decoder.decode(BatteryDevice.self, from: recordData) else {
                invalidRecords += 1
                continue
            }
            recovered.append(device)
        }
        guard !recovered.isEmpty else { return nil }
        return (recovered, invalidRecords)
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let fileExists = FileManager.default.fileExists(atPath: url.path)
            if fileExists && mustQuarantine {
                let quarantine = url.deletingLastPathComponent().appendingPathComponent("devices.corrupt-\(Int(Date.now.timeIntervalSince1970)).json")
                if !FileManager.default.fileExists(atPath: quarantine.path) {
                    try FileManager.default.copyItem(at: url, to: quarantine)
                }
            } else if fileExists {
                try Data(contentsOf: url).write(to: backupURL, options: .atomic)
            }

            let archive = BatteryDeviceArchive(version: 1, devices: devices)
            try JSONEncoder().encode(archive).write(to: url, options: .atomic)
            mustQuarantine = false
            if !showingRecoveryNotice { persistenceNotice = nil }
        } catch {
            persistenceNotice = "No se pudieron guardar los dispositivos: \(error.localizedDescription)"
            showingRecoveryNotice = false
        }
    }
}
