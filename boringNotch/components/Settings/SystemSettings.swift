//
//  SystemSettings.swift
//  boringNotch
//

import Defaults
import SwiftUI

/// Which cards the System tab shows (and the World clock cities).
struct SystemSettings: View {
    @Default(.systemCards) var systemCards
    @Default(.worldClockZones) var clockZones
    @State private var clockZonesText = ""

    private func isCardShown(_ card: SystemCard) -> Binding<Bool> {
        Binding(
            get: { systemCards.contains(card) },
            set: { show in
                systemCards.removeAll { $0 == card }
                if show { systemCards.append(card) }
            }
        )
    }

    /// Commits the typed cities and rewrites the field with what was understood (unknown names drop out).
    private func commitClockZones() {
        let zones = SystemData.parseZones(clockZonesText)
        clockZones = zones
        clockZonesText = zones.map(SystemData.city).joined(separator: ", ")
    }

    var body: some View {
        Form {
            Section {
                ForEach(SystemCard.allCases, id: \.self) { card in
                    Toggle(isOn: isCardShown(card)) {
                        Label(card.title, systemImage: card.icon)
                    }
                }
                if systemCards.contains(.clocks) {
                    TextField("World clock cities", text: $clockZonesText, prompt: Text("Tokyo, New York, London"))
                        .onSubmit(commitClockZones)
                }
            } header: {
                Text("System cards")
            } footer: {
                Text("Cards in the System tab, three per row; the notch grows with the rows. Screen time counts the hours the screen is on and unlocked. World clock takes up to 3 cities, confirmed with Return.")
            }
            .onAppear { clockZonesText = clockZones.map(SystemData.city).joined(separator: ", ") }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("System")
    }
}
