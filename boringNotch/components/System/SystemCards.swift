//
//  SystemCards.swift
//  boringNotch
//
//  The System tab's optional cards: Disk I/O, Bluetooth, Ports, World clock, Markets, Screen time.
//  Which ones show is `Defaults[.systemCards]` (Settings → Appearance). Parsing lives in SystemData.swift.
//

import AppKit
import Defaults
import SwiftUI

extension SystemView {
    /// Two rates in the same unit over the last minute: one shared axis, two lines (like the network card).
    var diskCard: some View {
        card("speedometer", "Disk I/O", status: nil) {
            legend(Palette.series1, "Read", "\(bytes(stats.diskReadPerSecond))/s")
            legend(Palette.series2, "Write", "\(bytes(stats.diskWritePerSecond))/s")
            Sparkline(series: [(diskReadHistory, Palette.series1), (diskWriteHistory, Palette.series2)],
                      length: Self.historyLength, maxValue: nil)
        }
    }

    /// Connected devices and what battery they report (system_profiler only knows devices that report one).
    var bluetoothCard: some View {
        let devices = bluetooth
        let (rows, more) = capped(devices ?? [])
        return card("headphones", "Bluetooth", status: nil) {
            if let devices {
                hero("\(devices.count)", sub: "connected")
                ForEach(rows) { detail($0.name, $0.battery ?? "--") }
                if more > 0 { detail("+\(more) more", "") }
            } else {
                hero("--")
            }
        }
    }

    /// Listening TCP ports of the user's own processes. Stopping asks twice: "x" arms, "Stop?" sends SIGTERM.
    var portsCard: some View {
        let (rows, more) = capped(ports)
        return card("server.rack", "Ports", status: nil) {
            hero("\(ports.count)", sub: "listening")
            ForEach(rows, id: \.self) { port in
                HStack(spacing: 4) {
                    Text(verbatim: ":\(port.port)").monospacedDigit()
                    Text(port.command).foregroundStyle(.gray).lineLimit(1)
                    Spacer(minLength: 4)
                    Button {
                        Task { await stop(port) }
                    } label: {
                        Group {
                            if armedPID == port.pid {
                                Text("Stop?").foregroundStyle(Palette.critical)
                            } else {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.gray)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .font(.system(size: 10))
            }
            if more > 0 { detail("+\(more) more", "") }
        }
    }

    /// Local time and date, then the configured cities (Settings → System), each with its own date: across
    /// the date line (Seoul vs New York) "same moment" can be another day.
    var clocksCard: some View {
        let zones = SystemData.worldClockCities(stored: clockCities, legacyZones: legacyClockZones)
            .compactMap { city in TimeZone(identifier: city.zone).map { (city, $0) } }
        return card("clock", "World clock", status: nil) {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 5) {
                    hero(context.date.formatted(date: .omitted, time: .shortened), sub: SystemData.city(TimeZone.current.identifier))
                    Text(context.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(.system(size: 10))
                        .foregroundStyle(.gray)
                    ForEach(zones, id: \.0) { city, zone in
                        let day = context.date.formatted(Date.FormatStyle(timeZone: zone).weekday(.abbreviated).month(.abbreviated).day())
                        let time = context.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))
                        detail(city.name, "\(day) \(time)")
                    }
                }
            }
        }
    }

    /// BTC as the hero; ETH and USD/KRW below. Price changes are signed as well as colored.
    var marketsCard: some View {
        card("chart.line.uptrend.xyaxis", "Markets", status: nil) {
            hero(markets.btc.map { usd($0.price) } ?? "--", sub: "BTC")
            quoteRow("BTC 24h", price: nil, change: markets.btc?.change)
            quoteRow("ETH", price: markets.eth.map { usd($0.price) }, change: markets.eth?.change)
            detail("USD/KRW", markets.usdKrw.map { $0.formatted(.currency(code: "KRW").presentation(.narrow).precision(.fractionLength(0))) } ?? "--")
        }
    }

    /// Time the screen was on and unlocked (not Apple's per-app Screen Time).
    var screenTimeCard: some View {
        let yesterday = screenTime.count >= 2 ? screenTime[screenTime.count - 2] : 0
        let earlier = screenTime.dropLast().filter { $0 > 0 }
        return card("hourglass", "Screen time", status: nil) {
            hero(SystemData.duration(screenTime.last ?? 0), sub: "today")
            detail("Yesterday", yesterday > 0 ? SystemData.duration(yesterday) : "--")
            detail("Daily avg", earlier.isEmpty ? "--" : SystemData.duration(earlier.reduce(0, +) / Double(earlier.count)))
            Sparkline(series: [(screenTime, Palette.series1)], length: 7, maxValue: nil)
        }
    }

    // MARK: - Helpers

    /// A ~150pt card fits hero + 4 rows; with more, 3 rows leave room for "+N more".
    private func capped<T>(_ items: [T]) -> (rows: ArraySlice<T>, more: Int) {
        let limit = items.count > 4 ? 3 : items.count
        return (items.prefix(limit), items.count - limit)
    }

    private func usd(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").presentation(.narrow).precision(.fractionLength(0)))
    }

    private func quoteRow(_ name: String, price: String?, change: Double?) -> some View {
        HStack(spacing: 4) {
            Text(name).foregroundStyle(.gray)
            Spacer(minLength: 4)
            if let price { Text(price).monospacedDigit() }
            if let change {
                Text(String(format: "%+.1f%%", change))
                    .monospacedDigit()
                    .foregroundStyle(change >= 0 ? Palette.good : Palette.critical)
            } else if price == nil {
                Text("--")
            }
        }
        .font(.system(size: 10))
        .lineLimit(1)
    }

    private func stop(_ port: ListeningPort) async {
        guard armedPID == port.pid else {
            armedPID = port.pid
            try? await Task.sleep(for: .seconds(3))
            if armedPID == port.pid { armedPID = nil }
            return
        }
        armedPID = nil
        if await XPCHelperClient.shared.terminateProcess(port.pid) == nil {
            ports.removeAll { $0.pid == port.pid }
        }
    }
}

// MARK: - Markets

enum MarketsClient {
    /// CoinGecko (keyless) for BTC/ETH in USD, Frankfurter (ECB rates, keyless) for USD/KRW.
    /// A failed source keeps `previous`.
    static func fetch(previous: MarketQuotes) async -> MarketQuotes {
        async let crypto = data("https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum&vs_currencies=usd&include_24hr_change=true")
        async let fx = data("https://api.frankfurter.dev/v1/latest?base=USD&symbols=KRW")
        return SystemData.parseMarkets(crypto: await crypto, fx: await fx, previous: previous)
    }

    private static func data(_ address: String) async -> Data? {
        guard let url = URL(string: address),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}

// MARK: - Screen time

/// Counts the time the screen is on and unlocked, per day, for the Screen time card. Runs from launch so the
/// history is there when the card gets switched on. A crash or quit loses at most the last minute.
@MainActor
final class ScreenTimeTracker {
    static let shared = ScreenTimeTracker()

    private var log = ScreenTimeLog(days: Defaults[.screenTimeDays])
    private var activeSince: Date?
    private var screensAsleep = false
    private var locked = false
    private var timer: Timer?

    func start() {
        guard timer == nil else { return }
        activeSince = Date()
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        // Displays sleep before the system does, but willSleep covers a sleep without a display event.
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in self.set(asleep: true) }
            }
        }
        // Wake only via the display: a dark wake (Power Nap, maintenance) isn't screen time.
        workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in self.set(asleep: false) }
        }
        distributed.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in self.set(locked: true) }
        }
        distributed.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in self.set(locked: false) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            Task { @MainActor in self.flush() }
        }
    }

    /// The last `count` days, oldest first, including the time since the last flush.
    func recentDays(_ count: Int) -> [Double] {
        var copy = log
        if let activeSince { copy.add(from: activeSince, to: Date()) }
        return copy.recent(count)
    }

    private func set(asleep: Bool) { screensAsleep = asleep; update() }
    private func set(locked: Bool) { self.locked = locked; update() }

    private func update() {
        if screensAsleep || locked {
            flush()
            activeSince = nil
        } else if activeSince == nil {
            activeSince = Date()
        }
    }

    private func flush() {
        guard let start = activeSince else { return }
        let now = Date()
        log.add(from: start, to: now)
        log.prune()
        activeSince = now
        Defaults[.screenTimeDays] = log.days
    }
}
