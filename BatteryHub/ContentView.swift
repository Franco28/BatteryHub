import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = PhoneModel()
    @State private var showingSettings = false
    @State private var pendingConnection: DiscoveredMac?

    private var devices: [BatteryDevice] {
        var all = model.store.devices
        if let index = all.firstIndex(where: { $0.id == model.phoneBatteryDevice.id }) { all[index] = model.phoneBatteryDevice }
        else { all.append(model.phoneBatteryDevice) }
        return all.sorted { $0.kind.rawValue < $1.kind.rawValue }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Dispositivos") {
                    ForEach(devices) { device in
                        NavigationLink(value: device.id) { DeviceRow(device: device) }
                    }
                        .onDelete { offsets in offsets.map { devices[$0] }.forEach(model.remove) }
                }
                Section("Mac en la red local") {
                    if model.discovery.devices.isEmpty {
                        Label("No se encontraron Macs con BatteryHub habilitado.", systemImage: "wifi.slash")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        SecureField("Clave de pareo de la Mac", text: $model.pairingCode)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                        ForEach(model.discovery.devices) { mac in
                            VStack(alignment: .leading, spacing: 6) {
                                Button { pendingConnection = mac } label: {
                                    Label(model.isConnecting ? "Conectando…" : (model.hasSavedPairing(for: mac) ? "Leer batería: \(mac.name)" : "Emparejar y leer: \(mac.name)"), systemImage: "laptopcomputer.and.iphone")
                                }
                                .disabled(model.isConnecting || (model.pairingCode.isEmpty && !model.hasSavedPairing(for: mac)))
                                if model.hasSavedPairing(for: mac), mac.deviceID != nil {
                                    Button {
                                        Task { await model.syncInventory(to: mac) }
                                    } label: {
                                        Label("Sincronizar dispositivos con esta Mac", systemImage: "arrow.triangle.2.circlepath.icloud")
                                            .font(.footnote)
                                    }
                                    .disabled(model.isConnecting)
                                }
                            }
                        }
                    }
                    if let status = model.pairingStatus { Text(status).font(.caption).foregroundStyle(.secondary) }
                }
                if let notice = model.store.persistenceNotice ?? model.history.persistenceNotice {
                    Section("Datos locales") {
                        Label(notice, systemImage: "exclamationmark.triangle")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button("Listo") {
                            model.store.dismissPersistenceNotice()
                            model.history.dismissPersistenceNotice()
                        }
                    }
                }
                Section {
                    Label("El iPhone comparte las últimas lecturas con el Watch cuando WatchConnectivity está disponible.", systemImage: "applewatch")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("BatteryHub")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: model.refresh) { Label("Actualizar", systemImage: "arrow.clockwise") }
                        .accessibilityLabel("Actualizar batería")
                    Button { showingSettings = true } label: { Image(systemName: "bell.badge") }
                        .accessibilityLabel("Configurar notificaciones")
                }
            }
            .navigationDestination(for: String.self) { id in
                if let device = devices.first(where: { $0.id == id }) {
                    BatteryDeviceDetailView(device: device, history: model.history)
                }
            }
            .sheet(isPresented: $showingSettings) { AlertSettingsView(alerts: model.alerts, devices: devices) }
            .task { model.refresh() }
            .task(id: pendingConnection?.id) {
                guard let pendingConnection else { return }
                await model.connect(to: pendingConnection)
                if self.pendingConnection?.id == pendingConnection.id { self.pendingConnection = nil }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active { model.refresh() } }
            .onChange(of: model.discovery.devices.map(\.id)) { _, _ in
                Task { await model.synchronizeKnownMacs() }
            }
            .onChange(of: model.phoneBatteryDevice) { _, _ in model.saveCurrent() }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in model.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in model.refresh() }
        }
    }
}

private struct AlertSettingsView: View {
    let alerts: BatteryAlerts
    let devices: [BatteryDevice]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Notificaciones") {
                    Toggle("Alertas locales de batería", isOn: Binding(get: { alerts.isEnabled }, set: { value in Task { await alerts.setEnabled(value) } }))
                    if let text = alerts.permissionText { Text(text).font(.footnote).foregroundStyle(.secondary) }
                    Text("Las alertas se evalúan cuando BatteryHub recibe una lectura; iOS no garantiza lecturas en segundo plano.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Umbral por dispositivo") {
                    ForEach(devices) { device in
                        Stepper("\(device.name): menos de \(alerts.threshold(for: device.id))%", value: Binding(get: { alerts.threshold(for: device.id) }, set: { alerts.setThreshold($0, for: device.id) }), in: 5...90, step: 5)
                    }
                    Text("También se envía una alerta crítica al 10% y una alerta al completar la carga.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Alertas")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } } }
        }
    }
}

private struct DeviceRow: View {
    let device: BatteryDevice
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: device.kind.symbol).font(.title2).frame(width: 32).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name).font(.headline)
                Label(device.condition.title, systemImage: device.condition == .charging ? "bolt.fill" : "battery.100percent")
                    .font(.caption).foregroundStyle(.secondary)
                Text(timestamp).font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            Text(device.percentageText).font(.title3.monospacedDigit().weight(.semibold))
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
    private var tint: Color { device.availability == .offline ? .secondary : (device.level ?? 100) <= 20 ? .red : .accentColor }
    private var timestamp: String {
        guard let date = device.lastReadAt else { return device.availability == .unsupported ? "Información no disponible" : "Sin lectura" }
        return device.isStale ? "Actualizado \(date.formatted(.relative(presentation: .named))) · desactualizado" : "Actualizado \(date.formatted(.relative(presentation: .named)))"
    }
}

private struct BatteryDeviceDetailView: View {
    let device: BatteryDevice
    let history: BatteryHistoryStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DeviceRow(device: device)
                BatteryHistoryChart(deviceID: device.id, history: history)
            }
            .padding()
        }
        .navigationTitle(device.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
