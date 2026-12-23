import Foundation

/// A way to say something, like "nhac {text} sau/trong {time}". See `FileSearchSpecs.md` and quick-answers.txt.
struct QuickPhrase {
    enum Part: Equatable {
        case word([String], isOptional: Bool)
        case slot(String)
    }

    let parts: [Part]
    var hasSlots: Bool { parts.contains { if case .slot = $0 { return true } else { return false } } }

    init(_ text: String) {
        parts = text.split(separator: " ").map { word in
            if word.hasPrefix("{") { return .slot(String(word.dropFirst().dropLast())) }
            let isOptional = word.hasSuffix("?")
            return .word((isOptional ? word.dropLast() : word).components(separatedBy: "/"), isOptional: isOptional)
        }
    }

    /// The ranges of words that stand in the slots, when `fits` takes each of them.
    func match(_ words: [String], isStart: Bool = false, _ fits: (String, Range<Int>) -> Bool) -> [Range<Int>]? {
        match(words, 0, 0, isStart, fits)
    }

    private func match(_ words: [String], _ part: Int, _ at: Int, _ isStart: Bool, _ fits: (String, Range<Int>) -> Bool) -> [Range<Int>]? {
        if at == words.count, isStart { return [] }
        guard part < parts.count else { return at == words.count ? [] : nil }
        switch parts[part] {
            case .word(let ways, let isOptional):
                if at < words.count, ways.contains(where: { $0 == words[at] || isStart && at == words.count - 1 && $0.hasPrefix(words[at]) }),
                    let rest = match(words, part + 1, at + 1, isStart, fits) { return rest }
                return isOptional ? match(words, part + 1, at, isStart, fits) : nil
            case .slot(let kind):
                guard at < words.count, !isStart else { return nil }
                for end in (at + 1...words.count).reversed() {
                    if let rest = match(words, part + 1, end, isStart, fits), fits(kind, at..<end) { return [at..<end] + rest }
                }
                return nil
        }
    }
}

/// Reads "1h30", "nua tieng", "15h30", "3 gio chieu", "14/2". The text is folded already.
enum QuickTimes {
    private static func groups(_ pattern: String, _ text: String) -> [String?]? {
        guard let match = try! NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
    }

    private static func size(_ unit: String) -> Double {
        if ["giay", "s", "sec", "second", "seconds"].contains(unit) { return 1 }
        return ["phut", "p", "ph", "m", "min", "mins", "minute", "minutes"].contains(unit) ? 60 : 3600
    }

    /// Seconds, a day at most.
    static func duration(_ text: String) -> Double? {
        var rest = text.replacingOccurrences(of: "nua tieng", with: "30 phut").replacingOccurrences(of: "nua gio", with: "30 phut").replacingOccurrences(of: "half an hour", with: "30 phut"), total = 0.0, last = 0.0
        while !rest.isEmpty {
            if rest == "ruoi", last >= 60 { total += last / 2; break }
            guard let found = groups(#"^(\d+(?:[.,]\d+)?)\s*(giay|seconds?|secs?|s|phut|ph|p|minutes?|mins?|m|tieng|gio|hours?|h)?(?![a-z])\s*"#, rest), let whole = found[0],
                let number = Double(found[1]!.replacingOccurrences(of: ",", with: ".")), found[2] != nil || last == 3600 || whole.count == text.count else { return nil }
            let unit = found[2].map(size) ?? 60
            guard last == 0 || unit < last else { return nil }
            total += number * unit
            last = unit
            rest.removeFirst(whole.count)
        }
        return total >= 1 && total <= 86400 ? total : nil
    }

    /// The next time the clock shows this. Without a part of the day, "3h" is whichever 3 o'clock comes first.
    static func clock(_ text: String, now: Date, calendar: Calendar) -> Date? {
        guard let found = groups(#"^(\d{1,2})(?:(?:h|:|\s*gio)\s*(\d{1,2}|ruoi)?)?\s*(sang|trua|chieu|toi|dem|am|pm)?$"#, text), let hour = Int(found[1]!), hour < 25,
            text.contains(where: { !$0.isNumber }) else { return nil }
        let minute = found[2] == "ruoi" ? 30 : found[2].flatMap { Int($0) } ?? 0
        guard minute < 60 else { return nil }
        let hours: [Int]
        switch found[3] {
            case "sang", "am": hours = [hour % 12]
            case "trua": hours = [hour < 6 ? hour + 12 : hour]
            case "chieu", "toi", "pm": hours = [hour < 12 ? hour + 12 : hour]
            case "dem": hours = [hour == 12 ? 0 : hour > 5 && hour < 12 ? hour + 12 : hour]
            default: hours = hour <= 12 && !found[1]!.hasPrefix("0") ? [hour % 12, hour % 12 + 12] : [hour]
        }
        return hours.compactMap { calendar.nextDate(after: now, matching: DateComponents(hour: $0 % 24, minute: minute, second: 0), matchingPolicy: .nextTime) }.min()
    }

    /// "14/2" is the next one, "14/2/2028" that one. From today on.
    static func day(_ text: String, now: Date, calendar: Calendar) -> Date? {
        guard let found = groups(#"^(?:ngay )?(\d{1,2})[/-](\d{1,2})(?:[/-](\d{4}))?$"#, text), let day = Int(found[1]!), let month = Int(found[2]!) else { return nil }
        return next(month: month, day: day, year: found[3].flatMap { Int($0) }, now: now, calendar: calendar)
    }

    static func next(month: Int, day: Int, year: Int?, now: Date, calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: now), this = calendar.component(.year, from: now)
        return (year.map { [$0] } ?? Array(this...this + 8)).lazy.compactMap { year -> Date? in
            let parts = DateComponents(year: year, month: month, day: day)
            guard let date = calendar.date(from: parts), calendar.component(.month, from: date) == month, calendar.component(.day, from: date) == day else { return nil }
            return date >= today ? date : nil
        }.first
    }
}
