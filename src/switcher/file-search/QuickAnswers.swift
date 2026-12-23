import Foundation

/// Something the search box can answer or do by itself, shown among the files.
struct QuickAnswer: Equatable {
    enum Act: Equatable { case copy(String), run(String) }
    struct Fact: Equatable { let label: String, value: String }
    let icon: String
    let title: String
    let subtitle: String
    let facts: [Fact]
    let act: Act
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
    private struct Command { let id: String, icon: String, name: String, ways: [String] }
    private static let longest = 80
    private static let shortestStart = 3
    private var commands = [Command]()
    private var ways = [String: String]()
    private var names = [String: String]()
    private var decimals = [String: Int]()
    private var connectors = Set<String>()
    private var texts = [String: String]()
    private let locale: Locale
    private let home: String

    /// `home` is the currency others are turned into when none is asked for.
    init(_ file: String, isVietnamese: Bool, locale: Locale, home: String) {
        (self.locale, self.home) = (locale, home)
        for line in file.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }, words = parts[0].split(separator: " ").map(String.init)
            guard words[0] != "to" else { connectors = Set(words.dropFirst()); continue }
            let name = parts[isVietnamese ? 1 : 2], others = parts.count > 3 ? parts[3].components(separatedBy: ",") : []
            switch words[0] {
                case "command": commands.append(Command(id: words[1], icon: words[2], name: name, ways: others))
                case "money":
                    (names[words[1]], decimals[words[1]]) = (name, Int(words[2])!)
                    others.forEach { ways[$0] = words[1] }
                default: texts[words[1]] = name
            }
        }
    }

    func text(_ key: String) -> String { texts[key] ?? key }

    private static func clean(_ query: String) -> String {
        FileSearchResolver.words(FileSearchResolver.fold(query)).joined(separator: " ")
    }

    // MARK: - Commands

    /// `isSure`: typed in full, so it may come before the files. What only starts like a command comes after the best of them.
    func command(_ query: String) -> (isSure: Bool, answers: [QuickAnswer]) {
        let query = Self.clean(query).replacingOccurrences(of: "-", with: "")
        if let command = commands.first(where: { $0.ways.contains(query) }) { return (true, [answer(command)]) }
        guard query.count >= Self.shortestStart else { return (false, []) }
        return (false, commands.filter { $0.ways.contains { $0.hasPrefix(query) } }.map(answer))
    }

    private func answer(_ command: Command) -> QuickAnswer {
        QuickAnswer(icon: command.icon, title: command.name, subtitle: text("command"), facts: [], act: .run(command.id))
    }

    // MARK: - Sums

    func sum(_ query: String) -> QuickAnswer? {
        let text = Self.clean(query)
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
        var text = Self.clean(query)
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
