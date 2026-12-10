//
//  CitySearch.swift
//  boringNotch
//
//  Finds a time zone from what people actually type: city, US state, country, Korean names, with typos.
//  The IANA list only knows representative cities ("Pennsylvania" is New York time), so a curated table
//  of states, big cities and Korean names sits on top of it. Foundation only.
//

import Foundation

struct CityMatch: Hashable {
    /// What the user picked ("Pennsylvania"), shown on the card; the time follows `zone`.
    let name: String
    /// IANA identifier, e.g. America/New_York.
    let zone: String
}

enum CitySearch {
    private struct Entry {
        let english: String
        let korean: String?
        let zone: String
        let curated: Bool  // hand-picked entries rank above the bare IANA city list
        let names: [String]  // folded: english, korean, aliases
    }

    /// english | korean | zone | aliases (comma separated). A zone must be an IANA identifier.
    // ponytail: hand-kept table; states with several zones use the one most people live in.
    private static let curated = """
    Alabama|앨라배마|America/Chicago|
    Alaska|알래스카|America/Anchorage|
    Arizona|애리조나|America/Phoenix|
    Arkansas|아칸소|America/Chicago|
    California|캘리포니아|America/Los_Angeles|CA
    Colorado|콜로라도|America/Denver|
    Connecticut|코네티컷|America/New_York|
    Delaware|델라웨어|America/New_York|
    Florida|플로리다|America/New_York|
    Georgia|조지아|America/New_York|
    Hawaii|하와이|Pacific/Honolulu|
    Idaho|아이다호|America/Boise|
    Illinois|일리노이|America/Chicago|
    Indiana|인디애나|America/Indiana/Indianapolis|
    Iowa|아이오와|America/Chicago|
    Kansas|캔자스|America/Chicago|
    Kentucky|켄터키|America/Kentucky/Louisville|
    Louisiana|루이지애나|America/Chicago|
    Maine|메인|America/New_York|
    Maryland|메릴랜드|America/New_York|
    Massachusetts|매사추세츠|America/New_York|
    Michigan|미시간|America/Detroit|
    Minnesota|미네소타|America/Chicago|
    Mississippi|미시시피|America/Chicago|
    Missouri|미주리|America/Chicago|
    Montana|몬태나|America/Denver|
    Nebraska|네브래스카|America/Chicago|
    Nevada|네바다|America/Los_Angeles|
    New Hampshire|뉴햄프셔|America/New_York|
    New Jersey|뉴저지|America/New_York|
    New Mexico|뉴멕시코|America/Denver|
    New York|뉴욕|America/New_York|NYC,New York City,NY
    North Carolina|노스캐롤라이나|America/New_York|
    North Dakota|노스다코타|America/Chicago|
    Ohio|오하이오|America/New_York|
    Oklahoma|오클라호마|America/Chicago|
    Oregon|오리건|America/Los_Angeles|
    Pennsylvania|펜실베이니아|America/New_York|PA
    Rhode Island|로드아일랜드|America/New_York|
    South Carolina|사우스캐롤라이나|America/New_York|
    South Dakota|사우스다코타|America/Chicago|
    Tennessee|테네시|America/Chicago|
    Texas|텍사스|America/Chicago|
    Utah|유타|America/Denver|
    Vermont|버몬트|America/New_York|
    Virginia|버지니아|America/New_York|
    Washington DC|워싱턴 DC|America/New_York|Washington,DC,워싱턴
    Washington State|워싱턴주|America/Los_Angeles|
    West Virginia|웨스트버지니아|America/New_York|
    Wisconsin|위스콘신|America/Chicago|
    Wyoming|와이오밍|America/Denver|
    Philadelphia|필라델피아|America/New_York|Philly
    Pittsburgh|피츠버그|America/New_York|
    Boston|보스턴|America/New_York|
    Atlanta|애틀랜타|America/New_York|
    Miami|마이애미|America/New_York|
    Orlando|올랜도|America/New_York|
    Chicago|시카고|America/Chicago|
    Houston|휴스턴|America/Chicago|
    Dallas|댈러스|America/Chicago|
    Austin|오스틴|America/Chicago|
    San Antonio|샌안토니오|America/Chicago|
    Nashville|내슈빌|America/Chicago|
    New Orleans|뉴올리언스|America/Chicago|
    Minneapolis|미니애폴리스|America/Chicago|
    Denver|덴버|America/Denver|
    Phoenix|피닉스|America/Phoenix|
    Las Vegas|라스베이거스|America/Los_Angeles|Vegas
    Los Angeles|로스앤젤레스|America/Los_Angeles|LA,로스엔젤레스
    San Francisco|샌프란시스코|America/Los_Angeles|SF,Silicon Valley,실리콘밸리
    San Jose|새너제이|America/Los_Angeles|
    San Diego|샌디에이고|America/Los_Angeles|
    Seattle|시애틀|America/Los_Angeles|
    Portland|포틀랜드|America/Los_Angeles|
    Honolulu|호놀룰루|Pacific/Honolulu|
    Anchorage|앵커리지|America/Anchorage|
    Toronto|토론토|America/Toronto|Canada,캐나다
    Montreal|몬트리올|America/Toronto|
    Vancouver|밴쿠버|America/Vancouver|
    Mexico City|멕시코시티|America/Mexico_City|Mexico,멕시코
    Sao Paulo|상파울루|America/Sao_Paulo|Brazil,브라질
    Buenos Aires|부에노스아이레스|America/Argentina/Buenos_Aires|Argentina,아르헨티나
    Seoul|서울|Asia/Seoul|Korea,South Korea,한국,대한민국
    Busan|부산|Asia/Seoul|Pusan
    Incheon|인천|Asia/Seoul|
    Tokyo|도쿄|Asia/Tokyo|Japan,일본,동경
    Osaka|오사카|Asia/Tokyo|
    Kyoto|교토|Asia/Tokyo|
    Beijing|베이징|Asia/Shanghai|China,중국,북경
    Shanghai|상하이|Asia/Shanghai|상해
    Shenzhen|선전|Asia/Shanghai|
    Guangzhou|광저우|Asia/Shanghai|
    Hong Kong|홍콩|Asia/Hong_Kong|
    Taipei|타이베이|Asia/Taipei|Taiwan,대만,타이페이
    Singapore|싱가포르|Asia/Singapore|
    Bangkok|방콕|Asia/Bangkok|Thailand,태국
    Hanoi|하노이|Asia/Ho_Chi_Minh|Vietnam,베트남
    Ho Chi Minh|호치민|Asia/Ho_Chi_Minh|Saigon
    Manila|마닐라|Asia/Manila|Philippines,필리핀
    Jakarta|자카르타|Asia/Jakarta|Indonesia,인도네시아
    Kuala Lumpur|쿠알라룸푸르|Asia/Kuala_Lumpur|Malaysia,말레이시아
    Mumbai|뭄바이|Asia/Kolkata|India,인도,Bombay
    Delhi|델리|Asia/Kolkata|New Delhi
    Bangalore|방갈로르|Asia/Kolkata|Bengaluru
    Dubai|두바이|Asia/Dubai|UAE
    Istanbul|이스탄불|Europe/Istanbul|Turkey,튀르키예,터키
    Moscow|모스크바|Europe/Moscow|Russia,러시아
    London|런던|Europe/London|UK,England,영국
    Manchester|맨체스터|Europe/London|
    Edinburgh|에든버러|Europe/London|Scotland
    Dublin|더블린|Europe/Dublin|Ireland,아일랜드
    Paris|파리|Europe/Paris|France,프랑스
    Lyon|리옹|Europe/Paris|
    Berlin|베를린|Europe/Berlin|Germany,독일
    Frankfurt|프랑크푸르트|Europe/Berlin|
    Munich|뮌헨|Europe/Berlin|München
    Amsterdam|암스테르담|Europe/Amsterdam|Netherlands,네덜란드
    Brussels|브뤼셀|Europe/Brussels|Belgium,벨기에
    Zurich|취리히|Europe/Zurich|Switzerland,스위스
    Geneva|제네바|Europe/Zurich|
    Rome|로마|Europe/Rome|Italy,이탈리아
    Milan|밀라노|Europe/Rome|
    Madrid|마드리드|Europe/Madrid|Spain,스페인
    Barcelona|바르셀로나|Europe/Madrid|
    Lisbon|리스본|Europe/Lisbon|Portugal,포르투갈
    Vienna|비엔나|Europe/Vienna|Austria,오스트리아,빈
    Prague|프라하|Europe/Prague|Czech,체코
    Warsaw|바르샤바|Europe/Warsaw|Poland,폴란드
    Athens|아테네|Europe/Athens|Greece,그리스
    Stockholm|스톡홀름|Europe/Stockholm|Sweden,스웨덴
    Oslo|오슬로|Europe/Oslo|Norway,노르웨이
    Helsinki|헬싱키|Europe/Helsinki|Finland,핀란드
    Copenhagen|코펜하겐|Europe/Copenhagen|Denmark,덴마크
    Cairo|카이로|Africa/Cairo|Egypt,이집트
    Johannesburg|요하네스버그|Africa/Johannesburg|South Africa,남아프리카
    Nairobi|나이로비|Africa/Nairobi|Kenya,케냐
    Lagos|라고스|Africa/Lagos|Nigeria,나이지리아
    Sydney|시드니|Australia/Sydney|Australia,호주
    Melbourne|멜버른|Australia/Melbourne|
    Brisbane|브리즈번|Australia/Brisbane|
    Perth|퍼스|Australia/Perth|
    Auckland|오클랜드|Pacific/Auckland|New Zealand,뉴질랜드
    """

    private static let index: [Entry] = {
        let curatedEntries: [Entry] = curated.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count == 4, TimeZone(identifier: fields[2]) != nil else { return nil }
            let aliases = fields[3].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let korean = fields[1].isEmpty ? nil : fields[1]
            return Entry(english: fields[0], korean: korean, zone: fields[2], curated: true,
                         names: ([fields[0], fields[1]] + aliases).filter { !$0.isEmpty }.map(fold))
        }
        let known = Set(curatedEntries.map { fold($0.english) })
        // Every IANA city the table doesn't already cover ("Reykjavik", "Kathmandu", ...).
        let iana: [Entry] = TimeZone.knownTimeZoneIdentifiers.compactMap { id in
            guard id.contains("/"), !id.hasPrefix("Etc/") else { return nil }
            let city = (id.split(separator: "/").last.map(String.init) ?? id).replacingOccurrences(of: "_", with: " ")
            guard !known.contains(fold(city)) else { return nil }
            return Entry(english: city, korean: nil, zone: id, curated: false, names: [fold(city)])
        }
        return curatedEntries + iana
    }()

    /// Best matches for what was typed, most relevant first. Handles prefixes ("seo"), other words
    /// ("york"), typos ("seol", "new yrok") and Korean input; an empty or unknown query returns nothing.
    static func search(_ query: String, limit: Int = 5) -> [CityMatch] {
        let wanted = fold(query)
        guard !wanted.isEmpty else { return [] }
        let hangul = query.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) }
        let scored: [(score: Int, entry: Entry)] = index.compactMap { entry in
            let score = entry.names.compactMap { score(wanted, against: $0) }.min()
            return score.map { ($0, entry) }
        }
        let ranked = scored.sorted {
            ($0.score, $0.entry.curated ? 0 : 1, $0.entry.english.count, $0.entry.english)
                < ($1.score, $1.entry.curated ? 0 : 1, $1.entry.english.count, $1.entry.english)
        }
        return ranked.prefix(limit).map { _, entry in
            CityMatch(name: hangul ? (entry.korean ?? entry.english) : entry.english, zone: entry.zone)
        }
    }

    /// Lower is better; nil is no match. 0 exact, 1 prefix, 2 word prefix, 3 contains, 4+ typo distance.
    private static func score(_ query: String, against name: String) -> Int? {
        if name == query { return 0 }
        if name.hasPrefix(query) { return 1 }
        if name.split(separator: " ").contains(where: { $0.hasPrefix(query) }) { return 2 }
        if query.count >= 3, name.contains(query) { return 3 }
        let allowed = query.count <= 3 ? 0 : query.count <= 6 ? 1 : 2
        guard allowed > 0 else { return nil }
        // Against the whole name and against its same-length start, so a typo still matches while typing.
        let distance = min(editDistance(query, name), editDistance(query, String(name.prefix(query.count))))
        return distance <= allowed ? 4 + distance : nil
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    private static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}
