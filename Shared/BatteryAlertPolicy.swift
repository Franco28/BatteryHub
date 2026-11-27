import Foundation

struct BatteryAlertState: Equatable, Sendable {
    var lowSent = false
    var criticalSent = false
    var fullSent = false
}

enum BatteryAlertKind: String, CaseIterable, Sendable {
    case low, critical, full
}

enum BatteryAlertPolicy {
    static func evaluate(
        level: Int,
        condition: BatteryCondition,
        threshold: Int,
        state: inout BatteryAlertState
    ) -> [BatteryAlertKind] {
        guard (0...100).contains(level) else { return [] }
        let threshold = min(90, max(5, threshold))
        var events: [BatteryAlertKind] = []

        if level <= 10 {
            if !state.criticalSent { events.append(.critical) }
            state.criticalSent = true
            state.lowSent = true
        } else if level <= threshold {
            if !state.lowSent { events.append(.low) }
            state.lowSent = true
        } else if level >= threshold + 5 {
            state.lowSent = false
        }

        if level >= 100 && condition == .full {
            if !state.fullSent { events.append(.full) }
            state.fullSent = true
        } else {
            state.fullSent = false
        }

        if level >= 15 { state.criticalSent = false }
        return events
    }
}
