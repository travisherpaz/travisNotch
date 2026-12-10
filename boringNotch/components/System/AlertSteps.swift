//
//  AlertSteps.swift
//  boringNotch
//
//  When a battery level or temperature has moved far enough to be worth a notch notice. Foundation only.
//

import Foundation

enum AlertSteps {
    /// A battery level step was crossed. Charging counts upward (…29 → 30 notices 30%), running on battery
    /// counts downward (…31 → 30 notices 30%). A jump over several steps (waking from sleep) is one notice,
    /// and the caller shows the current level.
    static func batteryStepCrossed(from old: Int, to new: Int, charging: Bool, step: Int) -> Bool {
        guard step > 0, old > 0, new > 0, old != new else { return false }
        if charging { return new > old && new / step > old / step }
        return new < old && (new + step - 1) / step < (old + step - 1) / step
    }
}

/// CPU temperature notices: one on reaching 50°C and on each further 10°C, one when it drops back to normal.
/// Readings wobble by a degree or two, so coming back down needs a margin (`hysteresis`); without it a
/// Mac idling right at a step would pop a notice every few seconds.
struct TemperatureSteps {
    static let start = 50
    static let step = 10
    static let hysteresis = 2.0

    enum Event: Equatable {
        case rose(to: Int)
        case cooled
    }

    /// Highest step already reported; 0 = normal.
    private(set) var level = 0

    mutating func update(_ temperature: Double) -> Event? {
        let reached = temperature >= Double(Self.start) ? Int(temperature) / Self.step * Self.step : 0
        if reached > level {
            level = reached
            return .rose(to: reached)
        }
        guard level > 0, temperature < Double(level) - Self.hysteresis else { return nil }
        if temperature < Double(Self.start) - Self.hysteresis {
            level = 0
            return .cooled
        }
        level = max(reached, Self.start)  // cooled a step but still warm: re-arm silently
        return nil
    }

    mutating func reset() { level = 0 }
}
