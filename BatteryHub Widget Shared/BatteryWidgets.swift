import AppIntents
import SwiftUI
import WidgetKit

struct BatteryWidgetDeviceEntity: AppEntity, Identifiable {
    let id: String
    let name: String

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Dispositivo")
    static let defaultQuery = BatteryWidgetDeviceQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct BatteryWidgetDeviceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [BatteryWidgetDeviceEntity] {
        BatteryWidgetSnapshotStore.load()
            .filter { identifiers.contains($0.id) }
            .map { BatteryWidgetDeviceEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [BatteryWidgetDeviceEntity] {
        BatteryWidgetSnapshotStore.load().map { BatteryWidgetDeviceEntity(id: $0.id, name: $0.name) }
    }
}

struct BatteryWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Dispositivo de batería"
    static let description = IntentDescription("Elegí un dispositivo o dejalo vacío para ver varios.")

    @Parameter(title: "Dispositivo") var device: BatteryWidgetDeviceEntity?

    init() { device = nil }
    init(device: BatteryWidgetDeviceEntity?) { self.device = device }
}

struct BatteryWidgetEntry: TimelineEntry {
    let date: Date
    let devices: [BatteryDevice]
    let selectedDeviceID: String?

    var selectedDevice: BatteryDevice? {
        guard let selectedDeviceID else { return nil }
        return devices.first { $0.id == selectedDeviceID }
    }
}

struct BatteryWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> BatteryWidgetEntry {
        BatteryWidgetEntry(date: .now, devices: [], selectedDeviceID: nil)
    }

    func snapshot(for configuration: BatteryWidgetConfiguration, in context: Context) async -> BatteryWidgetEntry {
        makeEntry(configuration)
    }

    func timeline(for configuration: BatteryWidgetConfiguration, in context: Context) async -> Timeline<BatteryWidgetEntry> {
        Timeline(entries: [makeEntry(configuration)], policy: .after(.now.addingTimeInterval(30 * 60)))
    }

    func recommendations() -> [AppIntentRecommendation<BatteryWidgetConfiguration>] {
        var recommendations = [AppIntentRecommendation(
            intent: BatteryWidgetConfiguration(),
            description: "Todos los dispositivos"
        )]
        recommendations += BatteryWidgetSnapshotStore.load().map { device in
            AppIntentRecommendation(
                intent: BatteryWidgetConfiguration(device: BatteryWidgetDeviceEntity(id: device.id, name: device.name)),
                description: device.name
            )
        }
        return recommendations
    }

    private func makeEntry(_ configuration: BatteryWidgetConfiguration) -> BatteryWidgetEntry {
        BatteryWidgetEntry(
            date: .now,
            devices: BatteryWidgetSnapshotStore.load(),
            selectedDeviceID: configuration.device?.id
        )
    }
}

struct BatteryWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BatteryWidgetEntry

    private var shownDevices: [BatteryDevice] {
        if let selected = entry.selectedDevice { return [selected] }
        let limit: Int
        switch family {
        case .systemSmall, .accessoryCircular, .accessoryInline: limit = 1
        case .systemMedium, .accessoryRectangular: limit = 3
        case .systemLarge: limit = 5
        default: limit = 8
        }
        return Array(entry.devices.prefix(limit))
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                circularContent
            case .accessoryInline:
                inlineContent
            default:
                listContent
            }
        }
        .containerBackground(.background, for: .widget)
    }

    @ViewBuilder private var circularContent: some View {
        if let device = shownDevices.first {
            VStack(spacing: 2) {
                Image(systemName: device.kind.symbol)
                    .font(.caption2)
                Text(device.percentageText)
                    .font(.headline.monospacedDigit())
                if device.isStale { Image(systemName: "clock.badge.exclamationmark").font(.system(size: 8)) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityDescription(for: device))
        } else {
            Image(systemName: "battery.0percent")
                .accessibilityLabel("Abrí BatteryHub para cargar dispositivos")
        }
    }

    private var inlineContent: some View {
        if let device = shownDevices.first {
            Label("\(device.name) \(device.percentageText)", systemImage: device.condition == .charging ? "bolt.fill" : device.kind.symbol)
        } else {
            Label("BatteryHub · sin lecturas", systemImage: "battery.0percent")
        }
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 5) {
            if shownDevices.isEmpty {
                Label("Abrí BatteryHub para cargar dispositivos", systemImage: "battery.0percent")
                    .font(.caption)
            } else {
                ForEach(shownDevices) { device in
                    HStack(spacing: 6) {
                        Image(systemName: device.kind.symbol)
                            .foregroundStyle(tint(for: device))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(device.name).lineLimit(1)
                            Text(device.condition.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 2)
                        if device.isStale { Image(systemName: "clock.badge.exclamationmark").accessibilityLabel("Desactualizado") }
                        Text(device.percentageText).font(.caption.monospacedDigit().weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(accessibilityDescription(for: device))
                }
            }
        }
    }

    private func tint(for device: BatteryDevice) -> Color {
        guard let level = device.level else { return .secondary }
        return level <= 20 ? .red : .primary
    }

    private func accessibilityDescription(for device: BatteryDevice) -> String {
        "\(device.name), \(device.percentageText), \(device.condition.title)\(device.isStale ? ", desactualizado" : "")"
    }
}

@main
struct BatteryHubWidgetBundle: WidgetBundle {
    var body: some Widget { BatteryDevicesWidget() }
}

struct BatteryDevicesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "BatteryHubDevicesWidget",
            intent: BatteryWidgetConfiguration.self,
            provider: BatteryWidgetProvider()
        ) { entry in
            BatteryWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Baterías")
        .description("Consultá las lecturas guardadas por BatteryHub.")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        #if os(watchOS)
        [.accessoryCircular, .accessoryRectangular, .accessoryInline]
        #elseif os(iOS)
        var families: [WidgetFamily] = [
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ]
        if #available(iOS 27.0, *) { families.append(.systemExtraLargePortrait) }
        return families
        #elseif os(macOS)
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
        if #available(macOS 27.0, *) { families.append(.systemExtraLargePortrait) }
        return families
        #else
        []
        #endif
    }
}
