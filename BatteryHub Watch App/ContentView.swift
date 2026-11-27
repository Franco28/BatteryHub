import SwiftUI

struct ContentView: View {
    @State private var model = WatchBatteryModel()
    @AppStorage("watchDeviceOrder") private var orderIDs = ""
    @State private var showingReorder = false

    private var orderedDevices: [BatteryDevice] {
        let preferred = orderIDs.split(separator: ",").enumerated().reduce(into: [String: Int]()) { result, item in result[String(item.element)] = item.offset }
        let original = Dictionary(uniqueKeysWithValues: model.devices.enumerated().map { ($0.element.id, $0.offset) })
        return model.devices.sorted {
            let lhs = preferred[$0.id] ?? (preferred.count + (original[$0.id] ?? 0))
            let rhs = preferred[$1.id] ?? (preferred.count + (original[$1.id] ?? 0))
            return lhs < rhs
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(orderedDevices) { device in
                    NavigationLink(value: device.id) { WatchDeviceRow(device: device) }
                }
                if model.devices.count <= 1 {
                    ContentUnavailableView("Abrí BatteryHub en el iPhone", systemImage: "iphone.and.arrow.forward", description: Text("El iPhone comparte las últimas lecturas disponibles con el Apple Watch."))
                }
            }
            .navigationTitle("Baterías")
            .navigationDestination(for: String.self) { id in
                if let device = model.devices.first(where: { $0.id == id }) { WatchDeviceDetail(device: device) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingReorder = true } label: { Image(systemName: "arrow.up.arrow.down") }
                        .accessibilityLabel("Ordenar dispositivos")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.refresh() } label: { Image(systemName: model.isRefreshing ? "arrow.clockwise" : "arrow.clockwise") }
                        .disabled(model.isRefreshing).accessibilityLabel("Actualizar")
                }
            }
            .refreshable { model.refresh() }
            .sheet(isPresented: $showingReorder) { WatchReorderView(devices: orderedDevices, orderIDs: $orderIDs) }
        }
    }
}

private struct WatchReorderView: View {
    let devices: [BatteryDevice]
    @Binding var orderIDs: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(devices.enumerated()), id: \.element.id) { index, device in
                    HStack {
                        Text(device.name).lineLimit(1)
                        Spacer(minLength: 4)
                        Button { move(index, by: -1) } label: { Image(systemName: "chevron.up") }
                            .disabled(index == 0).accessibilityLabel("Mover \(device.name) hacia arriba")
                        Button { move(index, by: 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(index == devices.count - 1).accessibilityLabel("Mover \(device.name) hacia abajo")
                    }
                }
            }
            .navigationTitle("Ordenar")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } } }
        }
    }

    private func move(_ index: Int, by offset: Int) {
        var reordered = devices
        let destination = index + offset
        guard reordered.indices.contains(destination) else { return }
        reordered.swapAt(index, destination)
        orderIDs = reordered.map(\.id).joined(separator: ",")
    }
}

private struct WatchDeviceRow: View {
    let device: BatteryDevice
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.kind.symbol).foregroundStyle(device.level.map { $0 <= 20 ? Color.red : Color.green } ?? .secondary)
            VStack(alignment: .leading) {
                Text(device.name).lineLimit(1)
                Text(device.condition.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(device.percentageText).font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WatchDeviceDetail: View {
    let device: BatteryDevice
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: device.kind.symbol).font(.largeTitle)
            Text(device.name).font(.headline)
            Text(device.percentageText).font(.system(size: 36, weight: .semibold, design: .rounded).monospacedDigit())
            Text(device.condition.title).font(.caption)
            Text(device.lastReadAt?.formatted(.relative(presentation: .named)) ?? "Sin lectura")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center).padding()
        .accessibilityElement(children: .combine)
    }
}
