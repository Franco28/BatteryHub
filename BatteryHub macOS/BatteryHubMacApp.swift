import SwiftUI

@main
struct BatteryHubMacApp: App {
    @State private var model = MacBatteryMonitor()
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
