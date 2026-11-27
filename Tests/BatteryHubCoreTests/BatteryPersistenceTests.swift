import Foundation
import Testing
@testable import BatteryHubCore

@MainActor
@Suite("Persistencia local")
struct BatteryPersistenceTests {
    @Test("la lista se guarda en formato versionado y vuelve a cargarse")
    func deviceStoreRoundTrip() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("devices.json")
        let store = BatteryStore(storageURL: file)
        store.upsert(device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42))

        let reloaded = BatteryStore(storageURL: file)
        #expect(reloaded.devices.map(\.id) == ["iphone.local"])
        #expect(reloaded.devices.first?.level == 42)
        let json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(json["version"] as? Int == 1)
    }

    @Test("un registro inválido no elimina dispositivos válidos ni el archivo original")
    func corruptRecordRecovery() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("devices.json")
        let valid = try JSONSerialization.jsonObject(with: JSONEncoder().encode(device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42)))
        var invalid = try #require(valid as? [String: Any])
        invalid["id"] = "watch.bad"
        invalid["kind"] = "watch"
        invalid["level"] = 150
        try JSONSerialization.data(withJSONObject: ["version": 1, "devices": [valid, invalid]]).write(to: file)

        let store = BatteryStore(storageURL: file)
        #expect(store.devices.map(\.id) == ["iphone.local"])
        #expect(store.persistenceNotice != nil)
        store.upsert(device(id: "watch.local", name: "Watch", kind: .watch, level: 88))
        #expect(store.persistenceNotice != nil)
        store.dismissPersistenceNotice()
        #expect(store.persistenceNotice == nil)

        let reloaded = BatteryStore(storageURL: file)
        #expect(Set(reloaded.devices.map(\.id)) == ["iphone.local", "watch.local"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).contains { $0.hasPrefix("devices.corrupt-") })
    }

    @Test("la copia de seguridad restaura una lista cuando el archivo principal es ilegible")
    func backupRecovery() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("devices.json")
        let store = BatteryStore(storageURL: file)
        store.upsert(device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42))
        store.upsert(device(id: "watch.local", name: "Watch", kind: .watch, level: 88))
        try Data("invalid".utf8).write(to: file)

        let recovered = BatteryStore(storageURL: file)
        #expect(recovered.devices.map(\.id) == ["iphone.local"])
        #expect(recovered.persistenceNotice != nil)
    }

    @Test("el formato de lista anterior se migra al guardar")
    func legacyDeviceArrayMigration() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("devices.json")
        let original = device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42)
        try JSONEncoder().encode([original]).write(to: file)

        let store = BatteryStore(storageURL: file)
        #expect(store.devices == [original])
        store.upsert(device(id: "watch.local", name: "Watch", kind: .watch, level: 88))
        let archive = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(archive["version"] as? Int == 1)
        #expect(FileManager.default.fileExists(atPath: file.appendingPathExtension("backup").path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).allSatisfy { !$0.hasPrefix("devices.corrupt-") })
    }

    @Test("el historial deduplica muestras cercanas, filtra por dispositivo y persiste")
    func historyDeduplicationAndPersistence() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let history = BatteryHistoryStore(storageURL: file)
        history.record([device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42, at: start)], now: start)
        history.record([device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 42, at: start.addingTimeInterval(60))], now: start.addingTimeInterval(60))
        history.record([device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 41, at: start.addingTimeInterval(120))], now: start.addingTimeInterval(120))

        let reloaded = BatteryHistoryStore(storageURL: file)
        #expect(reloaded.readings(for: "iphone.local", since: start).map(\.level) == [42, 41])
        #expect(reloaded.readings(for: "watch.local", since: start).isEmpty)
    }

    @Test("el historial descarta muestras vencidas y porcentajes inválidos")
    func historyRetentionAndValidation() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let history = BatteryHistoryStore(storageURL: file)
        history.record([
            device(id: "iphone.local", name: "iPhone", kind: .iphone, level: 60, at: now.addingTimeInterval(-BatteryHistoryStore.retentionInterval - 1)),
            device(id: "watch.local", name: "Watch", kind: .watch, level: 101, at: now)
        ], now: now)
        #expect(history.samples.isEmpty)
    }

    @Test("cada Mac conserva una identidad estable y una cuenta de pareo independiente")
    func stableMacIdentityAndSeparatePairingAccounts() throws {
        let suiteName = "BatteryHubTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let first = BatteryMacIdentity.persistentUUID(defaults: defaults, key: "machine")
        let second = BatteryMacIdentity.persistentUUID(defaults: defaults, key: "machine")
        let otherMac = UUID().uuidString.lowercased()

        #expect(first == second)
        #expect(BatteryMacIdentity.deviceID(for: first) != BatteryMacIdentity.deviceID(for: otherMac))
        #expect(BatteryMacIdentity.pairingAccount(for: BatteryMacIdentity.deviceID(for: first)) != BatteryMacIdentity.pairingAccount(for: BatteryMacIdentity.deviceID(for: otherMac)))
    }

    private func device(id: String, name: String, kind: BatteryDeviceKind, level: Int, at date: Date = .now) -> BatteryDevice {
        BatteryDevice(
            id: id,
            name: name,
            kind: kind,
            model: nil,
            level: level,
            condition: .discharging,
            availability: .available,
            lastReadAt: date,
            lastContactAt: date,
            source: "test",
            capabilities: ["batteryLevel"]
        )
    }

    private func temporaryDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("BatteryHubTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
