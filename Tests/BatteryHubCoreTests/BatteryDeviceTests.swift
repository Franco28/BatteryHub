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
