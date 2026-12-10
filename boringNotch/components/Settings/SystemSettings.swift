//
//  SystemSettings.swift
//  boringNotch
//

import Defaults
import SwiftUI

/// Which cards the System tab shows (up to `maxSystemCards`), in what order, and the World clock cities.
struct SystemSettings: View {
    @Default(.systemCards) var systemCards
    @Default(.worldClockCities) var clockCities
    @Default(.worldClockZones) var legacyClockZones
    @State private var cityQuery = ""

    private var cities: [WorldClockCity] {
        SystemData.worldClockCities(stored: clockCities, legacyZones: legacyClockZones)
    }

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

    private func addCity(_ match: CityMatch) {
        let list = cities
        guard list.count < SystemData.maxWorldClockCities, !list.contains(where: { $0.name == match.name }) else { return }
        clockCities = list + [WorldClockCity(name: match.name, zone: match.zone)]
        cityQuery = ""
    }

    /// "Eastern Time · UTC−5": the zone the clock will follow, so a pick is checked before it is added.
    private func zoneDetail(_ id: String) -> String {
        guard let zone = TimeZone(identifier: id) else { return id }
        return "\(zone.localizedName(for: .generic, locale: .current) ?? id) · \(SystemData.offsetText(zone))"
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
                    ForEach(cities, id: \.self) { city in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(city.name)
                                Text(zoneDetail(city.zone))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                clockCities = cities.filter { $0 != city }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .help("Remove \(city.name)")
                        }
                    }
                    if cities.count < SystemData.maxWorldClockCities {
                        let results = CitySearch.search(cityQuery)
                        TextField("Add city", text: $cityQuery, prompt: Text("City, state or country"))
                            .onSubmit { if let first = results.first { addCity(first) } }
                        ForEach(results, id: \.self) { match in
                            Button {
                                addCity(match)
                            } label: {
                                HStack {
                                    Text(match.name)
                                    Spacer()
                                    Text(zoneDetail(match.zone))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        if !cityQuery.trimmingCharacters(in: .whitespaces).isEmpty, results.isEmpty {
                            Text("No match. Try a nearby big city.")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("World clock (\(cities.count)/\(SystemData.maxWorldClockCities))")
                } footer: {
                    Text("Search a city, US state or country (Korean works too) and pick a result. The clock follows that place's time zone, so Pennsylvania shows New York time.")
                }
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("System")
    }
}
