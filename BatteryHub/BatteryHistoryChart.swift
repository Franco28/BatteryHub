import Charts
import SwiftUI

private enum BatteryHistoryWindow: String, CaseIterable, Identifiable {
    case day, week
    var id: String { rawValue }
    var title: String { self == .day ? "24 h" : "7 días" }
    func start(from date: Date) -> Date { date.addingTimeInterval(self == .day ? -24 * 60 * 60 : -7 * 24 * 60 * 60) }
}

struct BatteryHistoryChart: View {
    let deviceID: String
    let history: BatteryHistoryStore
    @State private var window: BatteryHistoryWindow = .day

    private var readings: [BatteryHistorySample] {
        history.readings(for: deviceID, since: window.start(from: .now))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Historial de batería").font(.headline)
                Spacer()
                Picker("Intervalo", selection: $window) {
                    ForEach(BatteryHistoryWindow.allCases) { item in Text(item.title).tag(item) }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }

            if readings.isEmpty {
                ContentUnavailableView("Sin historial todavía", systemImage: "chart.xyaxis.line", description: Text("Las lecturas se guardan cuando BatteryHub recibe datos del dispositivo."))
                    .frame(minHeight: 150)
            } else {
                Chart(readings) { reading in
                    AreaMark(
                        x: .value("Hora", reading.recordedAt),
                        y: .value("Batería", reading.level)
                    )
                    .foregroundStyle(.tint.opacity(0.12))
                    LineMark(
                        x: .value("Hora", reading.recordedAt),
                        y: .value("Batería", reading.level)
                    )
                    .interpolationMethod(.linear)
                    .foregroundStyle(.tint)
                    PointMark(
                        x: .value("Hora", reading.recordedAt),
                        y: .value("Batería", reading.level)
                    )
                    .foregroundStyle(.tint)
                }
                .chartYScale(domain: 0...100)
                .chartYAxis { AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                .frame(height: 190)
                Text("Historial local, hasta 30 días. La app no genera lecturas mientras no recibe datos.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let notice = history.persistenceNotice {
                Label(notice, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}
