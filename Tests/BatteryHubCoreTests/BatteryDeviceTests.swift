import Foundation
import Testing
@testable import BatteryHubCore

@Suite("Modelo de batería")
struct BatteryDeviceTests {
    @Test("un porcentaje fuera de rango se convierte en sin información")
    func invalidPercentage() {
        let device = BatteryDevice.local(id: "x", name: "Prueba", kind: .iphone, level: 101, condition: .unknown, source: "test")
        #expect(device.level == nil)
        #expect(device.availability == .unsupported)
        #expect(device.lastReadAt == nil)
        #expect(device.percentageText == "—")
    }

    @Test("cero por ciento es una lectura válida, distinta de sin información")
    func zeroIsAReading() {
        let device = BatteryDevice.local(id: "x", name: "Prueba", kind: .iphone, level: 0, condition: .discharging, source: "test")
        #expect(device.level == 0)
        #expect(device.availability == .available)
        #expect(device.percentageText == "0%")
    }

    @Test("estado de carga y disponibilidad se conservan en JSON")
    func roundTrip() throws {
        let device = BatteryDevice.local(id: "mac.local", name: "Mac", kind: .mac, level: 72, condition: .charging, source: "test")
        let decoded = try JSONDecoder().decode(BatteryDevice.self, from: JSONEncoder().encode(device))
        #expect(decoded == device)
        #expect(decoded.condition == .charging)
        #expect(decoded.availability == .available)
    }

    @Test("la falta de lectura no se presenta como dispositivo descargado")
    func unavailableIsNotZero() {
        let device = BatteryDevice.local(id: "watch.local", name: "Watch", kind: .watch, level: nil, condition: .unknown, source: "test")
        #expect(device.level == nil)
        #expect(device.availability == .unsupported)
        #expect(device.percentageText == "—")
    }

    @Test("JSON no permite lecturas fuera del rango real de batería")
    func decodedPercentageMustBeValid() throws {
        let device = BatteryDevice.local(id: "iphone.local", name: "iPhone", kind: .iphone, level: 50, condition: .discharging, source: "test")
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(device)) as? [String: Any])
        object["level"] = 101
        let invalidData = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(BatteryDevice.self, from: invalidData)
        }
    }

    @Test("JSON no permite identidad de dispositivo vacía")
    func decodedIdentityMustBeValid() throws {
        let device = BatteryDevice.local(id: "iphone.local", name: "iPhone", kind: .iphone, level: 50, condition: .discharging, source: "test")
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(device)) as? [String: Any])
        object["id"] = "  "
        let invalidData = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(BatteryDevice.self, from: invalidData)
        }
    }

    @Test("el mensaje cifrado se abre con la clave correcta y rechaza datos alterados")
    func authenticatedEnvelope() throws {
        let (code, key) = BatteryWire.newKey()
        let request = BatteryReadRequest(requestID: UUID(), nonce: UUID(), sequence: 1, operation: "readBattery")
        let sealed = try BatteryWire.seal(request, using: key)
        let opened = try BatteryWire.open(BatteryReadRequest.self, from: sealed, using: BatteryWire.key(fromBase64: code))
        #expect(opened.requestID == request.requestID)
        #expect(opened.nonce == request.nonce)
        #expect(opened.sequence == 1)

        var tampered = sealed
        tampered[tampered.count - 1] ^= 1
        #expect(throws: BatteryWireError.self) { try BatteryWire.open(BatteryReadRequest.self, from: tampered, using: key) }
    }

    @Test("el sobre de sincronización acepta el inventario válido y rechaza identidades falsas")
    func validateSyncSnapshot() throws {
        let phone = BatteryDevice.local(id: "iphone.local", name: "iPhone", kind: .iphone, level: 70, condition: .discharging, source: "UIDevice")
        let watch = BatteryDevice.local(id: "watch.local", name: "Apple Watch", kind: .watch, level: 50, condition: .charging, source: "WKInterfaceDevice")
        let macID = "mac.\(UUID().uuidString.lowercased())"
        let mac = BatteryDevice.local(id: macID, name: "Mac", kind: .mac, level: 90, condition: .charging, source: "IOKit")
        let valid = try BatteryWire.validatedDeviceSnapshot([phone, watch, mac], excluding: "mac.other")
        #expect(valid.map(\.id) == [phone.id, watch.id, mac.id])
        #expect(throws: BatteryWireError.self) {
            try BatteryWire.validatedDeviceSnapshot([phone, phone], excluding: "mac.other")
        }
        #expect(throws: BatteryWireError.self) {
            try BatteryWire.validatedDeviceSnapshot([phone], excluding: "iphone.local")
        }
        let oversized = (0..<65).map { index in
            BatteryDevice.local(id: "unknown.\(index)", name: "Device", kind: .accessory, level: 20, condition: .unknown, source: "test")
        }
        #expect(throws: BatteryWireError.self) {
            try BatteryWire.validatedDeviceSnapshot(oversized, excluding: "mac.other")
        }
    }

    @Test("la solicitud conserva compatibilidad con clientes antiguos y cifra el cliente nuevo")
    func requestCompatibilityAndClientIdentity() throws {
        let oldRequest = BatteryReadRequest(requestID: UUID(), nonce: UUID(), sequence: 1, operation: "readBattery")
        let (code, key) = BatteryWire.newKey()
        let oldData = try BatteryWire.seal(oldRequest, using: key)
        let oldDecoded = try BatteryWire.open(BatteryReadRequest.self, from: oldData, using: BatteryWire.key(fromBase64: code))
        #expect(oldDecoded.clientID == nil)

        let clientID = UUID().uuidString
        let newRequest = BatteryReadRequest(requestID: UUID(), nonce: UUID(), sequence: 2, operation: "readBattery", clientID: clientID)
        let newData = try BatteryWire.seal(newRequest, using: key)
        let newDecoded = try BatteryWire.open(BatteryReadRequest.self, from: newData, using: key)
        #expect(newDecoded.clientID == clientID)
        #expect(BatteryMacIdentity.clientSequenceAccount(for: clientID) != BatteryMacIdentity.clientSequenceAccount(for: UUID().uuidString))
        let (_, wrongKey) = BatteryWire.newKey()
        #expect(throws: BatteryWireError.self) {
            try BatteryWire.open(BatteryReadRequest.self, from: newData, using: wrongKey)
        }
    }

    @Test("el protocolo cifra la sincronización completa y su confirmación")
    func encryptedInventorySync() throws {
        let phone = BatteryDevice.local(id: "iphone.local", name: "iPhone", kind: .iphone, level: 70, condition: .discharging, source: "UIDevice")
        let watch = BatteryDevice.local(id: "watch.local", name: "Apple Watch", kind: .watch, level: 50, condition: .charging, source: "WKInterfaceDevice")
        let (code, key) = BatteryWire.newKey()
        let request = BatteryReadRequest(
            requestID: UUID(), nonce: UUID(), sequence: 3, operation: "syncDevices",
            clientID: UUID().uuidString, devices: [phone, watch]
        )
        let decodedRequest = try BatteryWire.open(BatteryReadRequest.self, from: BatteryWire.seal(request, using: key), using: BatteryWire.key(fromBase64: code))
        #expect(decodedRequest.operation == "syncDevices")
        #expect(decodedRequest.devices == [phone, watch])

        let response = BatteryReadResponse(requestID: request.requestID, nonce: request.nonce, device: nil, acceptedDeviceCount: 2)
        let decodedResponse = try BatteryWire.open(BatteryReadResponse.self, from: BatteryWire.seal(response, using: key), using: key)
        #expect(decodedResponse.device == nil)
        #expect(decodedResponse.acceptedDeviceCount == 2)
    }

    @Test("el nonce repetido se rechaza y los anteriores vencen al superar la ventana")
    func replayProtection() {
        var window = BatteryReplayWindow(capacity: 2)
        let first = UUID(), second = UUID(), third = UUID()
        let firstAccepted = window.accept(first)
        let replayAccepted = window.accept(first)
        let secondAccepted = window.accept(second)
        let thirdAccepted = window.accept(third)
        let evictedNonceAccepted = window.accept(first)
        #expect(firstAccepted)
        #expect(!replayAccepted)
        #expect(secondAccepted)
        #expect(thirdAccepted)
        #expect(evictedNonceAccepted)
    }

    @Test("un frame TCP puede llegar fragmentado")
    func fragmentedFrame() throws {
        var buffer = BatteryFrameBuffer()
        #expect(try buffer.append(Data("respuesta".utf8)) == nil)
        #expect(try buffer.append(Data([10])) == Data("respuesta".utf8))
    }

    @Test("el buffer rechaza frames grandes y bytes extra después del delimitador")
    func invalidFrames() {
        var oversized = BatteryFrameBuffer()
        #expect(throws: BatteryWireError.frameTooLarge) {
            try oversized.append(Data(repeating: 65, count: BatteryFrameBuffer.maximumPayloadSize + 2))
        }

        var trailing = BatteryFrameBuffer()
        #expect(throws: BatteryWireError.malformedFrame) {
            try trailing.append(Data([65, 10, 66]))
        }
    }
}
