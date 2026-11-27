import Foundation
import Observation

struct BatteryHistorySample: Codable, Equatable, Identifiable, Sendable {
    let deviceID: String
    let level: Int
    let recordedAt: Date

    var id: String { "\(deviceID)-\(recordedAt.timeIntervalSince1970)-\(level)" }
}

private struct BatteryHistoryArchive: Codable {
    let version: Int
    let samples: [BatteryHistorySample]
}

@MainActor
@Observable
final class BatteryHistoryStore {
    static let retentionInterval: TimeInterval = 30 * 24 * 60 * 60
    static let minimumSameLevelInterval: TimeInterval = 5 * 60
    static let maximumSampleCount = 20_000

    private(set) var samples: [BatteryHistorySample]
    private(set) var persistenceNotice: String?

    @ObservationIgnored private let url: URL
    @ObservationIgnored private let backupURL: URL
    @ObservationIgnored private var mustQuarantine = false
    @ObservationIgnored private var showingRecoveryNotice = false

    init(storageURL: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        url = storageURL ?? support.appendingPathComponent("BatteryHub", isDirectory: true).appendingPathComponent("battery-history.json")
        backupURL = url.appendingPathExtension("backup")

        let loaded = Self.load(primary: url, backup: backupURL)
        samples = Self.retained(loaded.samples, relativeTo: .now)
        persistenceNotice = loaded.notice
        mustQuarantine = loaded.mustQuarantine
        showingRecoveryNotice = loaded.notice != nil
    }

    func record(_ devices: [BatteryDevice], now: Date = .now) {
        let previousSamples = samples
        let cutoff = now.addingTimeInterval(-Self.retentionInterval)
        samples.removeAll { $0.recordedAt < cutoff }

        for device in devices {
            guard let level = device.level, let recordedAt = device.lastReadAt,
                  (0...100).contains(level), recordedAt <= now.addingTimeInterval(60),
                  recordedAt >= cutoff else { continue }

            let sample = BatteryHistorySample(deviceID: device.id, level: level, recordedAt: recordedAt)
            guard let latest = samples.last(where: { $0.deviceID == device.id }) else {
                samples.append(sample)
                continue
            }
            if latest.recordedAt == sample.recordedAt && latest.level == sample.level { continue }
            if latest.level == sample.level,
               sample.recordedAt.timeIntervalSince(latest.recordedAt) < Self.minimumSameLevelInterval { continue }
            samples.append(sample)
        }

        samples = Self.retained(samples, relativeTo: now)
        if samples != previousSamples { persist() }
    }

    func readings(for deviceID: String, since: Date) -> [BatteryHistorySample] {
        samples.filter { $0.deviceID == deviceID && $0.recordedAt >= since }
            .sorted { $0.recordedAt < $1.recordedAt }
    }

    func dismissPersistenceNotice() {
        persistenceNotice = nil
        showingRecoveryNotice = false
    }

    private static func retained(_ samples: [BatteryHistorySample], relativeTo date: Date) -> [BatteryHistorySample] {
        let cutoff = date.addingTimeInterval(-retentionInterval)
        let recent = samples.filter { $0.recordedAt >= cutoff && (0...100).contains($0.level) }
            .sorted { $0.recordedAt < $1.recordedAt }
        return Array(recent.suffix(maximumSampleCount))
    }

    private static func load(primary: URL, backup: URL) -> (samples: [BatteryHistorySample], notice: String?, mustQuarantine: Bool) {
        if let data = try? Data(contentsOf: primary), let samples = decode(data) {
            return (samples, nil, false)
        }
        if let data = try? Data(contentsOf: backup), let samples = decode(data) {
            return (samples, "Se restauró una copia del historial de batería.", true)
        }
        guard FileManager.default.fileExists(atPath: primary.path) else { return ([], nil, false) }
        return ([], "El historial está dañado; se conservará el archivo original antes de guardarlo de nuevo.", true)
    }

    private static func decode(_ data: Data) -> [BatteryHistorySample]? {
        let decoder = JSONDecoder()
        if let archive = try? decoder.decode(BatteryHistoryArchive.self, from: data), archive.version == 1 {
            return archive.samples.filter { (0...100).contains($0.level) }
        }
        if let samples = try? decoder.decode([BatteryHistorySample].self, from: data) {
            return samples.filter { (0...100).contains($0.level) }
        }
        return nil
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: url.path), mustQuarantine {
                let quarantine = url.deletingLastPathComponent().appendingPathComponent("battery-history.corrupt-\(Int(Date.now.timeIntervalSince1970)).json")
                if !FileManager.default.fileExists(atPath: quarantine.path) {
                    try FileManager.default.copyItem(at: url, to: quarantine)
                }
            } else if FileManager.default.fileExists(atPath: url.path) {
                try Data(contentsOf: url).write(to: backupURL, options: .atomic)
            }

            let archive = BatteryHistoryArchive(version: 1, samples: samples)
            try JSONEncoder().encode(archive).write(to: url, options: .atomic)
            mustQuarantine = false
            if !showingRecoveryNotice { persistenceNotice = nil }
        } catch {
            persistenceNotice = "No se pudo guardar el historial: \(error.localizedDescription)"
            showingRecoveryNotice = false
        }
    }
}
