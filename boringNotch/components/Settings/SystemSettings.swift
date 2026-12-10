//
//  SystemSettings.swift
//  boringNotch
//

import Defaults
import SwiftUI

/// Which cards the System tab shows (up to `maxSystemCards`), in what order, and the World clock cities.
struct SystemSettings: View {
    @Default(.systemCards) var systemCards
    @Default(.worldClockZones) var clockZones
    @State private var clockZonesText = ""

    private func isCardShown(_ card: SystemCard) -> Binding<Bool> {
        Binding(
            get: { systemCards.contains(card) },
            set: { show in
                systemCards.removeAll { $0 == card }
                if show, systemCards.count < maxSystemCards { systemCards.append(card) }
            }
        )
    }

    private func moveCard(_ dragged: String, onto target: String) -> Bool {
        guard let card = SystemCard(rawValue: dragged), let to = SystemCard(rawValue: target) else { return false }
        systemCards = SystemData.reordered(systemCards, moving: card, onto: to)
        return true
    }

    /// Commits the typed cities and rewrites the field with what was understood (unknown names drop out).
    private func commitClockZones() {
        let zones = SystemData.parseZones(clockZonesText)
        clockZones = zones
        clockZonesText = zones.map(SystemData.city).joined(separator: ", ")
    }

    var body: some View {
        let hidden = SystemCard.allCases.filter { !systemCards.contains($0) }
        Form {
            Section {
                ForEach(systemCards, id: \.self) { card in
                    HStack(spacing: 8) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.secondary)
                        Toggle(isOn: isCardShown(card)) {
                            Label(card.title, systemImage: card.icon)
                        }
                    }
                    .reorderable(card.rawValue, move: moveCard)
                }
            } header: {
                Text("Shown (\(systemCards.count)/\(maxSystemCards))")
            } footer: {
                Text("Drag a row up or down to reorder. The System tab holds up to \(maxSystemCards) cards, three per row; the notch grows with the rows. Screen time counts the hours the screen is on and unlocked.")
            }

            if !hidden.isEmpty {
                Section {
                    ForEach(hidden, id: \.self) { card in
                        Toggle(isOn: isCardShown(card)) {
                            Label(card.title, systemImage: card.icon)
                        }
                        .disabled(systemCards.count >= maxSystemCards)
                    }
                } header: {
                    Text("Not shown")
                } footer: {
                    if systemCards.count >= maxSystemCards {
                        Text("Turn a shown card off to add another.")
                    }
                }
            }

            if systemCards.contains(.clocks) {
                Section {
                    TextField("Cities", text: $clockZonesText, prompt: Text("Tokyo, New York, London"))
                        .onSubmit(commitClockZones)
                } header: {
                    Text("World clock")
                } footer: {
                    Text("Up to 3 cities, confirmed with Return.")
                }
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("System")
        .onAppear { clockZonesText = clockZones.map(SystemData.city).joined(separator: ", ") }
    }
}
