//
//  NotchAlert.swift
//  boringNotch
//
//  Short notices around the closed notch (text left of it, text right of it) for battery level steps and
//  CPU temperature, drawn like the Claude usage notice.
//

import Defaults
import SwiftUI

@MainActor
final class NotchAlert: ObservableObject {
    static let shared = NotchAlert()

    @Published private(set) var icon = "bell"
    @Published private(set) var title = ""
    @Published private(set) var detail = ""
    @Published private(set) var tint = Color.white

    func show(icon: String, title: String, detail: String, tint: Color = .white) {
        self.icon = icon
        self.title = title
        self.detail = detail
        self.tint = tint
        BoringViewCoordinator.shared.toggleExpandingView(status: true, type: .alert)
    }
}

/// Polls the CPU temperature (same reading as the System tab's Temp card) while "Temperature alerts" is on,
/// even when the System tab is closed, and posts a notice at 50°C and each further 10°C, then once on cooling.
@MainActor
final class TemperatureAlertMonitor {
    static let shared = TemperatureAlertMonitor()
    private var steps = TemperatureSteps()
    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        task = Task {
            while !Task.isCancelled {
                if Defaults[.temperatureAlerts] { await check() } else { steps.reset() }
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    private func check() async {
        guard let temperature = await XPCHelperClient.shared.systemStats().cpu else { return }
        let title = "CPU \(Int(temperature.rounded()))°C"
        switch steps.update(temperature) {
        case .rose(let level):
            let (word, tint): (String, Color) = switch level {
            case ..<60: ("Warming up", .white)
            case 60..<70: ("Warm", .yellow)
            case 70..<80: ("Hot", .orange)
            case 80..<90: ("Very hot", .red)
            default: ("Critical", .red)
            }
            NotchAlert.shared.show(icon: level >= 70 ? "thermometer.high" : "thermometer.medium", title: title, detail: word, tint: tint)
        case .cooled:
            NotchAlert.shared.show(icon: "thermometer.low", title: title, detail: "Back to normal", tint: .green)
        case nil:
            break
        }
    }
}
