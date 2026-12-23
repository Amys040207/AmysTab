import Foundation

/// Something the search box can answer or do by itself, shown among the files.
struct QuickAnswer: Equatable {
    enum Act: Equatable { case copy(String), run(String, [String] = []) }
    struct Fact: Equatable { let label: String, value: String }
    let icon: String
    let title: String
    let subtitle: String
    let facts: [Fact]
    let act: Act
    /// What can't be undone waits for a second Return
    var asksTwice = false
}

struct Exchange: Equatable { let amount: Double, from: String, to: String }

/// How much of each currency one US dollar buys.
struct ExchangeRates {
    let rates: [String: Double]
    let date: Date

    init?(_ json: Data) {
        guard let answer = try? JSONSerialization.jsonObject(with: json) as? [String: Any], answer["result"] as? String == "success",
            let rates = answer["rates"] as? [String: Double], rates["USD"] == 1, let time = answer["time_last_update_unix"] as? Double else { return nil }
        (self.rates, date) = (rates, Date(timeIntervalSince1970: time))
    }
}

/// Reads a typed question. See `FileSearchSpecs.md`.
struct QuickAnswers {
    private struct Command { let id: String, icon: String, how: String, link: String?, name: String, phrases: [QuickPhrase] }
    private struct Place { let name: String, at: [String], ways: Set<String> }
    private struct Unit { let group: String, size: Double, short: String, name: String }
    private static let longest = 120
    private static let shortestStart = 3
    private var commands = [Command]()
    private var ways = [String: String]()
    private var names = [String: String]()
    private var decimals = [String: Int]()
    private var connectors = Set<String>()
    private var texts = [String: String]()
    private var polite = [[String]]()
    private var sites = [Place](), pages = [Place](), days = [Place]()
    private var units = [String: [Unit]]()
    /// What people call an app, and its real names
    private var nicknames = [String: [String]]()
    /// The name of the app that is meant, among all of them or only the open ones.
    var findApp: (_ name: String, _ isOpen: Bool) -> String? = { _, _ in nil }
    var now: () -> Date = { Date() }
    private var calendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }()
    private let locale: Locale
    private let home: String

    /// `home` is the currency others are turned into when none is asked for.
    init(_ file: String, isVietnamese: Bool, locale: Locale, home: String) {
        (self.locale, self.home) = (locale, home)
        for line in file.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }, words = parts[0].split(separator: " ").map(String.init)
            guard words[0] != "to" else { connectors = Set(words.dropFirst()); continue }
            guard words[0] != "polite" else {
                polite = parts[0].dropFirst(7).split(separator: ",").map { $0.split(separator: " ").map(String.init) }.sorted { $0.count > $1.count }
                continue
            }
            let name = parts[isVietnamese || words[0] == "site" ? 1 : 2], others = parts.count > 3 ? parts[3].components(separatedBy: ",") : []
            switch words[0] {
                case "do": commands.append(Command(id: words[1], icon: words[2], how: words[3], link: nil, name: name, phrases: others.map { QuickPhrase($0) }))
                case "web": commands.append(Command(id: "url", icon: words[1], how: words[2], link: words[3], name: name, phrases: others.map { QuickPhrase($0) }))
                case "site": sites.append(Place(name: parts[1], at: [words[1]], ways: Set(parts[2].components(separatedBy: ","))))
                case "page": pages.append(Place(name: name, at: Array(words[1...2]), ways: Set(others)))
                case "day": days.append(Place(name: name, at: words[1].components(separatedBy: ","), ways: Set(others)))
                case "nickname": parts[1].components(separatedBy: ",").forEach { nicknames[$0] = parts[2].components(separatedBy: ",") }
                case "unit": others.forEach { units[$0, default: []].append(Unit(group: words[1], size: Double(words[2])!, short: words[3], name: name)) }
                case "money":
                    (names[words[1]], decimals[words[1]]) = (name, Int(words[2])!)
                    others.forEach { ways[$0] = words[1] }
                default: texts[words[1]] = name
            }
        }
    }

    func text(_ key: String, _ values: String...) -> String { Self.filled(texts[key] ?? key, values) }

    private static func filled(_ text: String, _ values: [String]) -> String {
        values.enumerated().reduce(text) { $0.replacingOccurrences(of: "{\($1.offset)}", with: $1.element) }
    }

    private static func clean(_ query: String) -> String {
        FileSearchResolver.words(FileSearchResolver.fold(query)).joined(separator: " ")
    }

    /// "25*4 bằng bao nhiêu", "25*4=", "đổi 5km sang mile"
    private static func question(_ query: String) -> String {
        var text = clean(query).replacingOccurrences(of: #"\s*(\b(la|bang|duoc)|=)?\s*\bbao nhieu\b"#, with: " sang", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(\s+sang|\s*=|\s*\?)+$"#, with: "", options: .regularExpression)
        return text.replacingOccurrences(of: #"^(doi|tinh) "#, with: "", options: .regularExpression)
    }

    // MARK: - Commands

    /// `isSure`: nothing else can be meant, so it may come before the files. The others come after the best of them.
    func command(_ query: String) -> (isSure: Bool, answers: [QuickAnswer]) {
        let typed = FileSearchResolver.words(query)
        guard query.count <= Self.longest, !typed.isEmpty else { return (false, []) }
        let words = typed.map { word -> String in
            let folded = FileSearchResolver.fold(word)
            return folded.contains(where: { $0.isNumber }) || folded == "-" ? folded : folded.replacingOccurrences(of: "-", with: "")
        }
        if typed.count == 1, let link = Self.link(typed[0]) {
            return (true, [QuickAnswer(icon: "🌐", title: typed[0], subtitle: text("online"), facts: [], act: .run("url", [link]))])
        }
        let meant = withoutPoliteness(words)
        for range in meant == 0..<words.count ? [meant] : [meant, 0..<words.count] {
            for command in commands {
                for phrase in command.phrases {
                    if let answer = answer(command, phrase, Array(typed[range]), Array(words[range])) { return (command.how != "files", [answer]) }
                }
            }
        }
        guard words.joined(separator: " ").count >= Self.shortestStart else { return (false, []) }
        let starts = commands.filter { $0.link == nil && $0.phrases.contains { !$0.hasSlots && $0.match(words, isStart: true, { _, _ in false }) != nil } }
        return (false, starts.filter { !$0.name.contains("{0}") }.map { answer($0, []) })
    }

    /// Searching the web is always possible: the last thing offered.
    func webSearch(_ query: String) -> QuickAnswer? {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard query.count >= 2, let google = commands.first(where: { $0.link?.contains("google.com/search?q={0}") == true }) else { return nil }
        return answer(google, [(query, query)])
    }

    /// "mở báo cáo giúp t": what to look for when no file has the whole of it in its name.
    func withoutVerb(_ query: String) -> String? {
        let typed = FileSearchResolver.words(query), range = withoutPoliteness(typed.map(FileSearchResolver.fold)), rest = typed[range]
        guard rest.count > 1, ["mo", "tim", "kiem", "xem", "open", "find"].contains(FileSearchResolver.fold(rest.first!)) else { return nil }
        return rest.dropFirst(FileSearchResolver.fold(typed[range.lowerBound + 1]) == "kiem" && rest.count > 2 ? 2 : 1).joined(separator: " ")
    }

    /// The whole name, else one that starts with it, else one with a word that does. The shortest wins.
    static func best(_ asked: String, among names: [String]) -> String? {
        guard asked.count >= 2 else { return nil }
        let folded = names.map { (name: $0, folded: FileSearchResolver.fold($0)) }.sorted { $0.folded.count < $1.folded.count }
        return (folded.first { $0.folded == asked } ?? (asked.count < 3 ? nil : folded.first { $0.folded.hasPrefix(asked) } ?? folded.first { $0.folded.contains(" " + asked) }))?.name
    }

    private func withoutPoliteness(_ words: [String]) -> Range<Int> {
        var range = 0..<words.count
        while let next = polite.lazy.compactMap({ (polite: [String]) -> Range<Int>? in
            guard polite.count < range.count else { return nil }
            if words[range].starts(with: polite) { return range.lowerBound + polite.count..<range.upperBound }
            return words[range].suffix(polite.count).elementsEqual(polite) ? range.lowerBound..<range.upperBound - polite.count : nil
        }).first { range = next }
        return range
    }

    private static let link = try! NSRegularExpression(pattern: #"^(https?://\S+|([a-z0-9-]+\.)+(com|vn|net|org|edu|gov|io|dev|me|site|co|tv|info)(/\S*)?)$"#, options: .caseInsensitive)

    private static func link(_ word: String) -> String? {
        guard link.firstMatch(in: word, range: NSRange(word.startIndex..., in: word)) != nil else { return nil }
        return word.lowercased().hasPrefix("http") ? word : "https://" + word
    }

    /// `values`: how each slot is shown, and what the action gets.
    private func answer(_ command: Command, _ values: [(shown: String, value: String)]) -> QuickAnswer {
        var title = Self.filled(command.name, values.map { $0.shown })
        title = title.prefix(1).uppercased() + title.dropFirst()
        guard let link = command.link else {
            return QuickAnswer(icon: command.icon, title: title, subtitle: text("command"), facts: [], act: .run(command.id, values.map { $0.value }), asksTwice: command.how == "twice")
        }
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_.~"))
        let filled = Self.filled(link, values.map { $0.value.addingPercentEncoding(withAllowedCharacters: safe) ?? "" })
        return QuickAnswer(icon: command.icon, title: title, subtitle: text("online"), facts: [], act: .run("url", [filled]))
    }

    private func answer(_ command: Command, _ phrase: QuickPhrase, _ typed: [String], _ words: [String]) -> QuickAnswer? {
        var found = [Int: (shown: String, value: String)]()
        guard let slots = phrase.match(words, { kind, range in
            found[range.lowerBound] = value(kind, typed[range].joined(separator: " "), words[range].joined(separator: " "))
            return found[range.lowerBound] != nil
        }) else { return nil }
        let values = slots.map { found[$0.lowerBound]! }
        let answer = answer(command, values)
        switch command.id {
            case "askDay": return copying(answer, dates(.full, .none).string(from: now()))
            case "askTime": return copying(answer, dates(.none, .short).string(from: now()))
            case "countdown": return countdown(answer, values[0])
            case "remind", "remindAt", "timer", "alarm": return timed(command, answer, phrase, values)
            default: return answer
        }
    }

    private func value(_ kind: String, _ typed: String, _ folded: String) -> (shown: String, value: String)? {
        switch kind {
            case "n":
                guard let number = Int(folded.hasSuffix("%") ? String(folded.dropLast()).trimmingCharacters(in: .whitespaces) : folded), (0...100).contains(number) else { return nil }
                return ("\(number)", "\(number)")
            case "time": return QuickTimes.duration(folded).map { (duration($0), "\($0)") }
            case "clock": return QuickTimes.clock(folded, now: now(), calendar: calendar).map { (dates(.none, .short).string(from: $0), "\($0.timeIntervalSince(now()))") }
            case "app", "running": return ([folded] + (nicknames[folded] ?? [])).lazy.compactMap { findApp($0, kind == "running") }.first.map { ($0, $0) }
            case "site": return sites.first { $0.ways.contains(folded) }.map { ($0.name, $0.at[0]) }
            case "page": return pages.first { $0.ways.contains(folded) }.map { ($0.name, $0.at.joined(separator: " ")) }
            case "day": return day(folded).map { ($0.name, "\($0.date.timeIntervalSince1970)") }
            default: return (typed, typed)
        }
    }

    private func dates(_ day: DateFormatter.Style, _ time: DateFormatter.Style) -> DateFormatter {
        let format = DateFormatter()
        format.locale = locale
        (format.dateStyle, format.timeStyle) = (day, time)
        return format
    }

    private func duration(_ seconds: Double) -> String {
        let all = Int(seconds), parts = [("hour", all / 3600), ("minute", all / 60 % 60), ("second", all % 60)]
        return parts.filter { $0.1 > 0 }.map { text($0.0, "\($0.1)") }.joined(separator: " ")
    }

    private func day(_ folded: String) -> (name: String, date: Date)? {
        if let date = QuickTimes.day(folded, now: now(), calendar: calendar) { return (dates(.long, .none).string(from: date), date) }
        guard let day = days.first(where: { $0.ways.contains(folded) }) else { return nil }
        return day.at.compactMap { text -> Date? in
            let parts = text.split(separator: "-").compactMap { Int($0) }
            return QuickTimes.next(month: parts[parts.count - 2], day: parts[parts.count - 1], year: parts.count == 3 ? parts[0] : nil, now: now(), calendar: calendar)
        }.min().map { (day.name, $0) }
    }

    private func copying(_ answer: QuickAnswer, _ title: String, _ subtitle: String? = nil) -> QuickAnswer {
        let title = title.prefix(1).uppercased() + title.dropFirst()
        return QuickAnswer(icon: answer.icon, title: title, subtitle: subtitle ?? text("result"), facts: [], act: .copy(title))
    }

    private func countdown(_ answer: QuickAnswer, _ day: (shown: String, value: String)) -> QuickAnswer {
        let date = Date(timeIntervalSince1970: Double(day.value)!)
        let left = calendar.dateComponents([.day], from: calendar.startOfDay(for: now()), to: date).day ?? 0
        let title = left == 0 ? text("dayToday", day.shown) : left == 1 ? text("dayTomorrow", day.shown) : text("daysLeft", "\(left)", day.shown)
        return copying(answer, title, dates(.full, .none).string(from: date))
    }

    /// The action gets the seconds, then what to say.
    private func timed(_ command: Command, _ answer: QuickAnswer, _ phrase: QuickPhrase, _ values: [(shown: String, value: String)]) -> QuickAnswer {
        let kinds = phrase.parts.compactMap { part -> String? in if case .slot(let kind) = part { return kind } else { return nil } }
        let said = kinds.firstIndex(of: "text").map { values[$0].value }, seconds = values[kinds.firstIndex(of: "text") == 0 && kinds.count > 1 ? 1 : 0].value
        let title = said.map { Self.filled(command.name, [$0]) } ?? answer.title
        let at = dates(.none, .short).string(from: now().addingTimeInterval(Double(seconds)!))
        return QuickAnswer(icon: answer.icon, title: title, subtitle: text("at", at), facts: [], act: .run("remind", [seconds, said ?? ""]))
    }

    // MARK: - Sums

    func sum(_ query: String) -> QuickAnswer? {
        let text = Self.question(query)
        guard text.count <= Self.longest, !Self.isDate(text), let value = Calculator.value(text, decimal: decimalMark, needsStep: true) else { return nil }
        return QuickAnswer(icon: "🧮", title: "= " + number(value, atMost: 10), subtitle: query.trimmingCharacters(in: .whitespaces),
            facts: [], act: .copy(number(value, atMost: 10, grouped: false)))
    }

    /// The names of files are full of those.
    private static func isDate(_ text: String) -> Bool {
        text.range(of: #"^(\d{1,4}([-/.])\d{1,2}\2\d{1,4}|\d{4}-\d{1,2})$"#, options: .regularExpression) != nil
    }

    private var decimalMark: Character { locale.decimalSeparator?.first ?? "." }

    private func number(_ value: Double, atMost digits: Int, atLeast least: Int = 0, grouped: Bool = true) -> String {
        let format = NumberFormatter()
        format.locale = locale
        format.numberStyle = .decimal
        format.usesGroupingSeparator = grouped
        format.minimumFractionDigits = least
        format.maximumFractionDigits = digits
        return format.string(from: NSNumber(value: value == 0 ? 0 : value)) ?? ""
    }

    // MARK: - Money

    func exchange(_ query: String) -> Exchange? {
        var text = Self.question(query)
        guard text.count <= Self.longest, text.contains(where: { $0.isNumber }) else { return nil }
        let first = String(text.prefix { !$0.isNumber && $0 != "(" }), leading = ways[first.trimmingCharacters(in: .whitespaces)]
        if leading != nil { text.removeFirst(first.count) }
        for end in (1...max(1, text.count)).reversed() where end <= text.count {
            let tail = text.dropFirst(end).split(separator: " ").map(String.init)
            guard let (from, to) = currencies(tail, leading), let amount = Calculator.value(String(text.prefix(end)), decimal: decimalMark, needsStep: false), amount > 0 else { continue }
            let target = to ?? (from == home ? home == "USD" ? "EUR" : "USD" : home)
            return from == target ? nil : Exchange(amount: amount, from: from, to: target)
        }
        return nil
    }

    /// What stands after the amount: "usd", "usd sang vnd", "sang usd", or nothing after a leading "$".
    private func currencies(_ words: [String], _ leading: String?) -> (String, String?)? {
        if words.isEmpty { return leading.map { ($0, nil) } }
        if let leading { return second(words).map { (leading, $0) } }
        for count in (1...words.count).reversed() {
            guard let from = ways[words.prefix(count).joined(separator: " ")] else { continue }
            if count == words.count { return (from, nil) }
            if let to = second(Array(words.dropFirst(count))) { return (from, to) }
        }
        return connectors.contains(words[0]) ? second(words).map { (home, $0) } : nil
    }

    private func second(_ words: [String]) -> String? {
        ways[words.joined(separator: " ")] ?? (connectors.contains(words[0]) ? ways[words.dropFirst().joined(separator: " ")] : nil)
    }

    func answer(_ exchange: Exchange, _ table: ExchangeRates, date: String) -> QuickAnswer? {
        guard let from = table.rates[exchange.from], let to = table.rates[exchange.to], from > 0 else { return nil }
        let value = exchange.amount / from * to
        // "1 VND = 0.00004 USD" tells nobody anything
        let (one, other, rate) = to / from < 0.01 ? (exchange.to, exchange.from, from / to) : (exchange.from, exchange.to, to / from)
        return QuickAnswer(icon: "💵", title: money(value, exchange.to), subtitle: money(exchange.amount, exchange.from) + " · " + names[exchange.from]!, facts: [
            .init(label: text("rate"), value: "1 \(one) = " + money(rate, other)), .init(label: text("updated"), value: date),
            .init(label: text("source"), value: "exchangerate-api.com")], act: .copy(number(value, atMost: digits(value, exchange.to), grouped: false)))
    }

    private func money(_ value: Double, _ code: String) -> String {
        let digits = digits(value, code)
        return number(value, atMost: digits, atLeast: value == value.rounded() ? 0 : min(digits, 2)) + " " + code
    }

    /// A small amount of a strong currency would be rounded to nothing.
    private func digits(_ value: Double, _ code: String) -> Int { value >= 1 ? decimals[code]! : value >= 0.01 ? 4 : 8 }
}

extension QuickAnswers {
    /// "5 km sang mile", "37.5 c to f". Both units are needed: "5 m" alone may be anything.
    func conversion(_ query: String) -> QuickAnswer? {
        let text = Self.question(query)
        guard text.count <= Self.longest, text.contains(where: { $0.isNumber }) else { return nil }
        // the shortest number first: "5 k" would be 5000, and "m" the unit
        for end in 1...text.count {
            let words = text.dropFirst(end).split(separator: " ").map(String.init)
            guard words.count > 1, let (from, to) = bothUnits(words), let amount = Calculator.value(String(text.prefix(end)), decimal: decimalMark, needsStep: false) else { continue }
            let value = from.group == "heat" ? from.short == "°C" ? amount * 1.8 + 32 : (amount - 32) / 1.8 : amount * from.size / to.size
            let digits = abs(value) >= 1 ? 4 : 8
            return QuickAnswer(icon: "📏", title: number(value, atMost: digits) + " " + to.short, subtitle: number(amount, atMost: 8) + " " + from.short + " · " + from.name,
                facts: [], act: .copy(number(value, atMost: digits, grouped: false)))
        }
        return nil
    }

    private func bothUnits(_ words: [String]) -> (Unit, Unit)? {
        for count in 1..<words.count {
            var rest = words.dropFirst(count)
            if connectors.contains(rest.first!), rest.count > 1 { rest = rest.dropFirst() }
            let others = units[rest.joined(separator: " ")] ?? []
            for from in units[words.prefix(count).joined(separator: " ")] ?? [] {
                if let to = others.first(where: { $0.group == from.group && $0.short != from.short }) { return (from, to) }
            }
        }
        return nil
    }
}

/// + - × ÷ ^ %, brackets, and Vietnamese short ways: 500k, 2tr, 1tr5, 3 tỷ. The text is folded already.
private struct Calculator {
    private let text: [Character]
    private let decimal: Character
    private var at = 0
    private var steps = 0

    static func value(_ text: String, decimal: Character, needsStep: Bool) -> Double? {
        let text = text.replacingOccurrences(of: " cua ", with: "*").replacingOccurrences(of: " of ", with: "*")
        var calculator = Calculator(text: Array(text), decimal: decimal)
        guard let value = calculator.sum(), calculator.peek == nil, value.isFinite, !needsStep || calculator.steps > 0 else { return nil }
        // 0.1 + 0.2. Whole numbers are exact up to 2^53
        return value == value.rounded() && abs(value) < 9e15 ? value : Double(String(format: "%.12g", value))
    }

    private init(text: [Character], decimal: Character) { (self.text, self.decimal) = (text, decimal) }

    private var peek: Character? {
        mutating get {
            while at < text.count, text[at] == " " { at += 1 }
            return at < text.count ? text[at] : nil
        }
    }

    private mutating func take(_ marks: String) -> Character? {
        guard let next = peek, marks.contains(next) else { return nil }
        at += 1
        return next
    }

    private mutating func sum() -> Double? {
        guard var total = product()?.value else { return nil }
        while let sign = take("+-−") {
            guard let right = product() else { return nil }
            steps += 1
            // 200 + 10% adds a tenth of the 200
            let value = right.isPercent ? total * right.value : right.value
            total += sign == "+" ? value : -value
        }
        return total
    }

    private mutating func product() -> (value: Double, isPercent: Bool)? {
        guard var (total, isPercent) = power() else { return nil }
        while let sign = take("*x×/÷:") {
            guard let (right, _) = power() else { return nil }
            steps += 1
            isPercent = false
            total = "/÷:".contains(sign) ? total / right : total * right
        }
        return (total, isPercent)
    }

    private mutating func power() -> (value: Double, isPercent: Bool)? {
        if take("-−") != nil { return power().map { (-$0.value, $0.isPercent) } }
        guard let base = atom() else { return nil }
        if take("%") != nil {
            steps += 1
            return (base / 100, true)
        }
        guard take("^") != nil else { return (base, false) }
        steps += 1
        return power().map { (pow(base, $0.value), false) }
    }

    private mutating func atom() -> Double? {
        if take("(") != nil {
            guard let inside = sum(), take(")") != nil else { return nil }
            return inside
        }
        _ = peek
        let start = at
        while at < text.count, text[at].isASCII, text[at].isNumber || text[at] == "." || text[at] == "," { at += 1 }
        guard let value = number(String(text[start..<at])) else { return nil }
        return shortened(value)
    }

    /// Both marks may stand between thousands. A lone one before three digits is read the way this computer writes numbers.
    private func number(_ digits: String) -> Double? {
        let marks = digits.filter { !$0.isNumber }
        guard digits.first?.isNumber == true, digits.last?.isNumber == true else { return nil }
        guard let last = marks.last else { return Double(digits) }
        let parts = digits.split(separator: last, omittingEmptySubsequences: false)
        let isGrouping = marks.count > 1 ? Set(marks).count == 1 : last != decimal && parts[1].count == 3 && parts[0].count <= 3 && parts[0] != "0"
        guard isGrouping || marks.filter({ $0 == last }).count == 1 else { return nil }
        let groups = isGrouping ? digits.split(separator: last) : parts[0].split(whereSeparator: { !$0.isNumber })
        guard groups.dropFirst().allSatisfy({ $0.count == 3 }), groups[0].count <= 3 || groups.count == 1 else { return nil }
        return Double(groups.joined() + (isGrouping ? "" : "." + parts[1]))
    }

    private mutating func shortened(_ value: Double) -> Double? {
        let before = at
        _ = peek
        let start = at
        while at < text.count, text[at].isLetter { at += 1 }
        let size: Double
        switch String(text[start..<at]) {
            case "k", "ngan", "nghin": size = 1e3
            case "tr", "trieu": size = 1e6
            case "ty", "ti": size = 1e9
            default:
                at = before
                return value
        }
        // 1tr5 is a million and a half
        guard size > 1e3, at < text.count, let half = text[at].wholeNumberValue, at + 1 == text.count || !text[at + 1].isNumber else { return value * size }
        at += 1
        return value * size + Double(half) * size / 10
    }
}
