import Foundation
import Testing
@testable import BatteryHubCore

@Suite("Políticas de batería")
struct BatteryPoliciesTests {
    @Test("las alertas de nivel bajo se deduplican y se habilitan de nuevo con histéresis")
    func lowBatteryAlertHysteresis() {
        var state = BatteryAlertState()
        #expect(BatteryAlertPolicy.evaluate(level: 20, condition: .discharging, threshold: 20, state: &state) == [.low])
        #expect(BatteryAlertPolicy.evaluate(level: 15, condition: .discharging, threshold: 20, state: &state).isEmpty)
        #expect(BatteryAlertPolicy.evaluate(level: 25, condition: .discharging, threshold: 20, state: &state).isEmpty)
        #expect(!state.lowSent)
        #expect(BatteryAlertPolicy.evaluate(level: 18, condition: .discharging, threshold: 20, state: &state) == [.low])
    }

    @Test("la alerta crítica y la de carga completa se reinician al salir de su condición")
    func criticalAndFullAlertReset() {
        var state = BatteryAlertState()
        #expect(BatteryAlertPolicy.evaluate(level: 10, condition: .discharging, threshold: 20, state: &state) == [.critical])
        #expect(BatteryAlertPolicy.evaluate(level: 14, condition: .discharging, threshold: 20, state: &state).isEmpty)
        #expect(BatteryAlertPolicy.evaluate(level: 15, condition: .discharging, threshold: 20, state: &state).isEmpty)
        #expect(BatteryAlertPolicy.evaluate(level: 10, condition: .discharging, threshold: 20, state: &state) == [.critical])
        #expect(BatteryAlertPolicy.evaluate(level: 100, condition: .full, threshold: 20, state: &state) == [.full])
        #expect(BatteryAlertPolicy.evaluate(level: 100, condition: .full, threshold: 20, state: &state).isEmpty)
        #expect(BatteryAlertPolicy.evaluate(level: 99, condition: .charging, threshold: 20, state: &state).isEmpty)
        #expect(BatteryAlertPolicy.evaluate(level: 100, condition: .full, threshold: 20, state: &state) == [.full])
    }

    @Test("el selector del widget prioriza el dispositivo elegido y limita la lista")
    func widgetSelectionAndLimit() {
        let devices = [
            BatteryDevice.local(id: "iphone.local", name: "iPhone", kind: .iphone, level: 80, condition: .discharging, source: "test"),
            BatteryDevice.local(id: "watch.local", name: "Watch", kind: .watch, level: 60, condition: .charging, source: "test"),
            BatteryDevice.local(id: "mac.local", name: "Mac", kind: .mac, level: 40, condition: .charging, source: "test")
        ]
        #expect(BatteryWidgetSelection.devices(from: devices, selectedID: "watch.local", limit: 1).map(\.id) == ["watch.local"])
        #expect(BatteryWidgetSelection.devices(from: devices, selectedID: nil, limit: 2).map(\.id) == ["iphone.local", "watch.local"])
        #expect(BatteryWidgetSelection.devices(from: devices, selectedID: "missing", limit: 1).map(\.id) == ["iphone.local"])
    }
}
