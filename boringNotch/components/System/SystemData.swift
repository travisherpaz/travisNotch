//
//  SystemData.swift
//  boringNotch
//
//  Parsing and bookkeeping for the System tab's optional cards. Foundation only, so it compiles on its own.
//

import Foundation

struct ListeningPort: Hashable {
    let port: Int
    let pid: Int32
    let command: String
}

struct BluetoothDevice: Equatable, Identifiable {
    let name: String
    /// "87%" for a single battery, "L90 R95 C100" for earbuds + case; nil when the device reports none.
    let battery: String?
    var id: String { name }
}

struct Quote: Equatable {
    let price: Double
    /// 24h change in percent.
    let change: Double
}

struct MarketQuotes: Equatable {
    var btc: Quote?
    var eth: Quote?
    var usdKrw: Double?
}

enum SystemData {
    /// Ephemeral-range ports and Apple's own listeners are noise next to dev servers.
    // ponytail: name/range heuristic; make it a user-editable list if it hides something wanted.
    private static let hiddenCommands: Set = ["ControlCenter", "rapportd"]
    private static let ephemeralStart = 49152

    /// `lsof -nP -iTCP -sTCP:LISTEN -F pcn`: "p<pid>", "c<command>", then one "n<address>:<port>" per socket.
    /// One entry per (pid, port): a server listening on IPv4 and IPv6 shows up twice in lsof.
    static func parsePorts(_ output: String) -> [ListeningPort] {
        var ports: [ListeningPort] = []
        var seen = Set<String>()
        var pid: Int32?
        var command = ""
        for line in output.split(whereSeparator: \.isNewline) {
            let value = line.dropFirst()
            switch line.first {
            case "p": pid = Int32(value); command = ""
            case "c": command = String(value)
            case "n":
                guard let pid, let port = value.split(separator: ":").last.flatMap({ Int($0) }),
                      port < ephemeralStart, !hiddenCommands.contains(command),
                      seen.insert("\(pid):\(port)").inserted else { continue }
                ports.append(ListeningPort(port: port, pid: pid, command: command))
            default: break
            }
        }
        return ports.sorted { ($0.port, $0.pid) < ($1.port, $1.pid) }
    }

    /// `system_profiler SPBluetoothDataType -json`: connected devices live under `device_connected`, each a
    /// one-key dictionary `{ name: { device_batteryLevelMain / Left / Right / Case: "87%", ... } }`.
    static func parseBluetooth(_ json: Data) -> [BluetoothDevice] {
        guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let controllers = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        return controllers.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }.compactMap { entry in
            guard let (name, info) = entry.first, let info = info as? [String: Any] else { return nil }
            func level(_ part: String) -> String? {
                (info["device_batteryLevel" + part] as? String).map { $0.replacingOccurrences(of: "%", with: "") }
            }
            if let main = level("Main") { return BluetoothDevice(name: name, battery: main + "%") }
            let parts = [("L", "Left"), ("R", "Right"), ("C", "Case")].compactMap { short, part in
                level(part).map { short + $0 }
            }
            return BluetoothDevice(name: name, battery: parts.isEmpty ? nil : parts.joined(separator: " "))
        }
    }

    /// CoinGecko `simple/price` (usd + 24h change) and Frankfurter `latest?base=USD&symbols=KRW`.
    /// A source that failed (nil / unparsable) keeps its previous values.
    static func parseMarkets(crypto: Data?, fx: Data?, previous: MarketQuotes = MarketQuotes()) -> MarketQuotes {
        var quotes = previous
        if let crypto, let root = try? JSONSerialization.jsonObject(with: crypto) as? [String: Any] {
            func quote(_ id: String) -> Quote? {
                guard let coin = root[id] as? [String: Any], let price = (coin["usd"] as? NSNumber)?.doubleValue else { return nil }
                return Quote(price: price, change: (coin["usd_24h_change"] as? NSNumber)?.doubleValue ?? 0)
            }
            quotes.btc = quote("bitcoin") ?? quotes.btc
            quotes.eth = quote("ethereum") ?? quotes.eth
        }
        if let fx, let root = try? JSONSerialization.jsonObject(with: fx) as? [String: Any],
           let rate = ((root["rates"] as? [String: Any])?["KRW"] as? NSNumber)?.doubleValue {
            quotes.usdKrw = rate
        }
        return quotes
    }

    /// "Seoul", "new york" or "America/New_York" → the tz identifier; nil if no zone matches.
    static func resolveZone(_ name: String) -> String? {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: " ", with: "_")
        guard !wanted.isEmpty else { return nil }
        let identifiers = TimeZone.knownTimeZoneIdentifiers
        return identifiers.first { $0.lowercased() == wanted } ?? identifiers.first { $0.lowercased().hasSuffix("/" + wanted) }
    }

    /// Comma-separated zone names → identifiers (unknown names dropped, duplicates removed, at most `limit`).
    static func parseZones(_ text: String, limit: Int = 3) -> [String] {
        var zones: [String] = []
        for name in text.split(separator: ",") {
            if let zone = resolveZone(String(name)), !zones.contains(zone) { zones.append(zone) }
        }
        return Array(zones.prefix(limit))
    }

    /// "America/New_York" → "New York".
    static func city(_ identifier: String) -> String {
        (identifier.split(separator: "/").last.map(String.init) ?? identifier).replacingOccurrences(of: "_", with: " ")
    }

    /// Calendar days `zone` is ahead of (+1) or behind (-1) the local day at `date`.
    static func dayOffset(of zone: TimeZone, at date: Date, localCalendar: Calendar = .current) -> Int {
        var there = localCalendar
        there.timeZone = zone
        // Calendar.ordinality ignores the zone, so compare the wall-clock dates in a neutral calendar.
        var neutral = Calendar(identifier: .gregorian)
        neutral.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        func day(_ calendar: Calendar) -> Date { neutral.date(from: calendar.dateComponents([.year, .month, .day], from: date)) ?? date }
        return neutral.dateComponents([.day], from: day(localCalendar), to: day(there)).day ?? 0
    }

    /// Drag-and-drop reorder: `item` takes the place of `target` (before it when dragged up/left, after it
    /// when dragged down/right). Unknown items leave the list unchanged.
    static func reordered<T: Equatable>(_ items: [T], moving item: T, onto target: T) -> [T] {
        guard item != target, let from = items.firstIndex(of: item), let to = items.firstIndex(of: target) else { return items }
        var result = items
        result.remove(at: from)
        result.insert(item, at: to)
        return result
    }

    /// "3h 42m", "42m".
    static func duration(_ seconds: Double) -> String {
        let minutes = Int(max(seconds, 0) / 60)
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }
}

/// Seconds the screen was on and unlocked, per local day ("yyyy-MM-dd").
struct ScreenTimeLog {
    static let keepDays = 14
    var days: [String: Double] = [:]

    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Adds [start, end), split at local midnights so an overnight session credits both days.
    mutating func add(from start: Date, to end: Date, calendar: Calendar = .current) {
        var cursor = start
        while cursor < end {
            let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: cursor)) ?? end
            let sliceEnd = min(end, midnight)
            days[Self.key(cursor, calendar: calendar), default: 0] += sliceEnd.timeIntervalSince(cursor)
            cursor = sliceEnd
        }
    }

    /// The last `count` days, oldest first, ending with the day of `date`.
    func recent(_ count: Int, endingAt date: Date = Date(), calendar: Calendar = .current) -> [Double] {
        (0..<count).reversed().map { back in
            let day = calendar.date(byAdding: .day, value: -back, to: date) ?? date
            return days[Self.key(day, calendar: calendar)] ?? 0
        }
    }

    mutating func prune(endingAt date: Date = Date(), calendar: Calendar = .current) {
        let oldest = Self.key(calendar.date(byAdding: .day, value: -(Self.keepDays - 1), to: date) ?? date, calendar: calendar)
        days = days.filter { $0.key >= oldest }
    }
}
