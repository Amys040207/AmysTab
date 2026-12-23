import Foundation

struct Snippet: Equatable {
    let before: String
    let match: String
    let after: String
}

/// Finds a phrase inside long texts. Works on UTF-16 units, folded one for one, so a place in the folded text is the same place in the original.
enum DeepText {
    private static let glanceLines = 40

    /// The first lines of a file, when they are plain text.
    static func glance(_ data: Data) -> String? {
        guard !data.contains(0), !data.starts(with: Data("%PDF".utf8)) else { return nil }
        // the last character may be cut in half
        guard let text = (0...3).lazy.compactMap({ String(data: data.dropLast($0), encoding: .utf8) }).first else { return nil }
        let lines = text.trimmingCharacters(in: .newlines).split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline }).prefix(glanceLines)
        let shown = lines.map { $0.prefix(200).replacingOccurrences(of: "\t", with: "    ") }.joined(separator: "\n")
        return shown.contains { !$0.isWhitespace } ? shown : nil
    }

    static let longest = 60_000
    private static let lower = table { $0.lowercased() }
    private static let plain = table { $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).replacingOccurrences(of: "đ", with: "d") }

    private static func table(_ change: (String) -> String) -> [UInt16] {
        (0..<UInt16(0x2000)).map { unit in
            guard let scalar = Unicode.Scalar(unit) else { return unit }
            let changed = Array(change(String(scalar)).utf16)
            return changed.count == 1 ? changed[0] : unit
        }
    }

    private static func mapped(_ units: [UInt16], _ table: [UInt16]) -> [UInt16] { units.map { $0 < 0x2000 ? table[Int($0)] : $0 } }

    static func squeeze(_ text: String) -> String {
        text.prefix(longest * 2).split(whereSeparator: { $0.isWhitespace || $0 == "\0" }).joined(separator: " ").precomposedStringWithCanonicalMapping.prefix(longest).description
    }

    static func fold(_ text: String) -> String { String(decoding: mapped(Array(text.precomposedStringWithCanonicalMapping.utf16), plain), as: UTF16.self) }

    static func isWordPart(_ unit: UInt16) -> Bool { Unicode.Scalar(unit).map { CharacterSet.alphanumerics.contains($0) } ?? true }

    /// Matches start at the start of a word. Accents count once the query has some: "đăng" doesn't find "đang", "dang" finds both.
    static func find(_ phrase: String, in text: String) -> Snippet? {
        let wanted = Array(phrase.precomposedStringWithCanonicalMapping.utf16), units = Array(text.utf16)
        let foldedWanted = mapped(wanted, plain), lowerWanted = mapped(wanted, lower)
        guard !wanted.isEmpty, units.count >= wanted.count else { return nil }
        let isExact = foldedWanted != lowerWanted
        let folded = mapped(units, isExact ? lower : plain), target = isExact ? lowerWanted : foldedWanted
        for start in 0...(units.count - target.count) where folded[start] == target[0] {
            guard start == 0 || !isWordPart(folded[start - 1]), folded[start..<(start + target.count)].elementsEqual(target) else { continue }
            return snippet(units, start..<(start + target.count))
        }
        return nil
    }

    private static func snippet(_ units: [UInt16], _ match: Range<Int>) -> Snippet {
        let from = match.lowerBound > 24 ? (units[..<(match.lowerBound - 1)].suffix(24).firstIndex(of: 32).map { $0 + 1 } ?? match.lowerBound) : 0
        let to = min(units.count, match.upperBound + 140)
        func text(_ range: Range<Int>) -> String { String(decoding: units[range], as: UTF16.self) }
        return Snippet(before: (from > 0 ? "…" : "") + text(from..<match.lowerBound), match: text(match), after: text(match.upperBound..<to))
    }

    /// The text of a Word, Excel or PowerPoint part.
    static func ofXml(_ xml: String) -> String {
        var text = "", tag = "", isTag = false
        for character in xml {
            if character == "<" { isTag = true; tag = ""; continue }
            if !isTag { text.append(character); continue }
            if character != ">" { tag.append(character); continue }
            isTag = false
            if ["/w:p", "/a:p", "/si", "/w:tc", "w:tab/", "w:br/", "a:br/"].contains(tag) { text.append(" ") }
        }
        return [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&amp;", "&")].reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
}
