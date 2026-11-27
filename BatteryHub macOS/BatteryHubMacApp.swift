import Charts
import SwiftUI

@main
struct BatteryHubMacApp: App {
    @State private var model: MacBatteryMonitor
    @State private var service: MacBatteryService
    @State private var loginItem = LoginAtStart()

    init() {
        let monitor = MacBatteryMonitor()
        _model = State(initialValue: monitor)
        _service = State(initialValue: MacBatteryService(monitor: monitor))
    }
    var body: some Scene {
        MenuBarExtra("BatteryHub", systemImage: "battery.100percent") {
            MacMenuView(model: model, service: service, loginItem: loginItem)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MacMenuView: View {
    let model: MacBatteryMonitor
    let service: MacBatteryService
    let loginItem: LoginAtStart
    @State private var historyWindow = false
    @State private var confirmingPairingRotation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "laptopcomputer")
                Text("BatteryHub").font(.headline)
                Spacer()
                Text(model.device.percentageText).font(.title3.monospacedDigit().weight(.semibold))
            }
            Label(model.device.condition.title, systemImage: model.device.condition == .charging ? "bolt.fill" : "powerplug")
            if let lastReadAt = model.device.lastReadAt {
                Text("Actualizado \(lastReadAt.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Esta Mac no informa una batería integrada.").font(.caption).foregroundStyle(.secondary)
            }
            if !model.history.samples.isEmpty {
                HStack {
                    Text("Historial").font(.caption.weight(.semibold))
                    Spacer()
                    Picker("Intervalo", selection: $historyWindow) {
                        Text("24 h").tag(false)
                        Text("7 días").tag(true)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 120)
                }
                let start = Date.now.addingTimeInterval(historyWindow ? -7 * 24 * 60 * 60 : -24 * 60 * 60)
                let readings = model.history.readings(for: model.device.id, since: start)
                if readings.isEmpty {
                    Text("Sin historial todavía").font(.caption).foregroundStyle(.secondary)
                } else {
                    Chart(readings) { reading in
                        LineMark(x: .value("Hora", reading.recordedAt), y: .value("Batería", reading.level))
                            .foregroundStyle(.tint)
                        AreaMark(x: .value("Hora", reading.recordedAt), y: .value("Batería", reading.level))
                            .foregroundStyle(.tint.opacity(0.12))
                        PointMark(x: .value("Hora", reading.recordedAt), y: .value("Batería", reading.level))
                            .foregroundStyle(.tint)
                    }
                    .chartYScale(domain: 0...100)
                    .chartYAxis { AxisMarks(position: .leading, values: [0, 50, 100]) }
                    .frame(height: 90)
                }
            } else {
                Label("El historial se completa cuando BatteryHub recibe lecturas.", systemImage: "chart.xyaxis.line")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let notice = model.history.persistenceNotice {
                Label(notice, systemImage: "exclamationmark.triangle")
                    .font(.caption2).foregroundStyle(.secondary)
                Button("Listo") { model.history.dismissPersistenceNotice() }
            }
            Divider()
            Button("Actualizar ahora", systemImage: "arrow.clockwise") { model.refresh() }
            Toggle("Compartir en la red local", isOn: Binding(get: { service.isEnabled }, set: service.setEnabled))
            if service.isEnabled {
                Text("Clave de pareo (copiala en el iPhone)").font(.caption2).foregroundStyle(.secondary)
                Text(service.pairingCode).font(.system(.caption, design: .monospaced)).textSelection(.enabled).lineLimit(2)
                Button("Copiar clave") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(service.pairingCode, forType: .string)
                }
                Button("Cambiar clave de pareo…") { confirmingPairingRotation = true }
                    .confirmationDialog(
                        "¿Cambiar la clave de esta Mac?",
                        isPresented: $confirmingPairingRotation,
                        titleVisibility: .visible
                    ) {
                        Button("Cambiar clave", role: .destructive) { service.rotatePairingCode() }
                        Button("Cancelar", role: .cancel) { }
                    } message: {
                        Text("Los iPhone que usaban la clave anterior deberán emparejarse de nuevo con esta Mac.")
                    }
            }
            if let error = service.errorMessage { Text(error).font(.caption2).foregroundStyle(.red) }
            Divider()
            Toggle("Iniciar al iniciar sesión", isOn: Binding(get: { loginItem.isEnabled }, set: loginItem.setEnabled))
            if let error = loginItem.errorMessage { Text(error).font(.caption2).foregroundStyle(.red) }
            Divider()
            Button("Salir de BatteryHub") { NSApplication.shared.terminate(nil) }
        }
        .padding(14).frame(width: 280)
        .task { model.refresh() }
    }
}
