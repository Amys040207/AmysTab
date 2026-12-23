import Foundation

/// The kinds the results can be narrowed to, in the order of the chips.
enum FoundKind: CaseIterable {
    case app, folder, image, video, document, other

    static let filters: [FoundKind] = [.app, .document, .image, .video, .folder]

    init(typeTree: [String]) {
        if typeTree.contains("com.apple.application") { self = .app }
        else if typeTree.contains("public.image") { self = .image }
        else if typeTree.contains("public.movie") { self = .video }
        else if typeTree.contains("public.folder") { self = .folder }
        else if typeTree.contains(where: Self.documentTypes.contains) { self = .document }
        else { self = .other }
    }

    static let documentTypes = ["public.composite-content", "public.text", "public.spreadsheet", "public.presentation"]
}

struct FoundItem: Equatable {
    let path: String
    let name: String
    let kind: FoundKind
    var modifiedAt: Date?
    var size: Int64?
    var typeName: String?
    /// The words around the match, when it is inside the file
    var snippet: Snippet?
    /// Not a file at all, but something the search box did by itself
    var answer: QuickAnswer?

    init(path: String, name: String, kind: FoundKind, modifiedAt: Date? = nil, size: Int64? = nil, typeName: String? = nil, snippet: Snippet? = nil) {
        (self.path, self.name, self.kind, self.modifiedAt, self.size, self.typeName, self.snippet) = (path, name, kind, modifiedAt, size, typeName, snippet)
    }

    init(_ answer: QuickAnswer) {
        self.init(path: "", name: answer.title, kind: .other)
        self.answer = answer
    }
}

/// Which files match, and in which order. See `FileSearchSpecs.md`.
enum FileSearchResolver {
    static let limit = 80
    static let bestNames = 4
    private static let noisyFolders: Set<String> = ["node_modules", "DerivedData", "__pycache__", "site-packages", "venv", "Pods"]
    private static let packages = [".app", ".framework", ".bundle", ".photoslibrary", ".xcodeproj", ".xcassets", ".lproj", ".plugin", ".appex"]

    static func words(_ query: String) -> [String] { query.split(whereSeparator: { $0.isWhitespace }).map(String.init) }

    /// `name` is folded already
    static func matches(_ name: String, _ foldedWords: [String]) -> Bool { !foldedWords.isEmpty && foldedWords.allSatisfy { name.contains($0) } }

    /// Whether each word starts a word of the name, "lab" in "FaceLab.swift" included. From four letters on it may also be
    /// inside one, but never inside a code like "0c9c619aa2eb5ae1686", where anything is found by accident.
    static func isMeant(_ name: String, _ foldedWords: [String]) -> Bool {
        let letters = Array(name), whole = Array(fold(name))
        let folded = whole.count == letters.count ? whole : letters.map { fold(String($0)).first ?? $0 }
        let isPart = letters.map { $0.isLetter || $0.isNumber }
        var starts = [Bool](repeating: true, count: letters.count), isCode = [Bool](repeating: false, count: letters.count)
        var first = 0
        while first < letters.count {
            guard isPart[first] else { first += 1; continue }
            let end = isPart[first...].firstIndex(of: false) ?? letters.count
            let token = first..<end
            let changes = token.dropFirst().filter { letters[$0].isNumber != letters[$0 - 1].isNumber }.count
            for at in token {
                isCode[at] = changes >= 4
                let before = at > first ? letters[at - 1] : nil, after = at + 1 < end ? letters[at + 1] : nil
                starts[at] = before.map { before in
                    changes < 4 && (letters[at].isNumber != before.isNumber
                        || letters[at].isUppercase && (before.isLowercase || before.isUppercase && after?.isLowercase == true))
                } ?? true
            }
            first = end
        }
        return foldedWords.allSatisfy { word in
            let word = Array(word)
            guard !word.isEmpty, word.count <= folded.count else { return false }
            return (0...(folded.count - word.count)).contains { at in
                (starts[at] || word.count >= 4 && !isCode[at]) && folded[at..<(at + word.count)].elementsEqual(word)
            }
        }
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil).replacingOccurrences(of: "đ", with: "d")
    }

    /// Caches, hidden folders and the insides of packages: never what someone looks for by name.
    static func isNoisyFolder(_ name: String) -> Bool { name.hasPrefix(".") || noisyFolders.contains(name) || packages.contains { name.hasSuffix($0) } }

    static func isNoise(_ path: String, home: String) -> Bool {
        if path.hasPrefix(home + "/Library/") { return true }
        let parents = path.split(separator: "/").map(String.init)
        guard let name = parents.last, !name.hasPrefix(".") else { return true }
        return parents.dropLast().contains(where: isNoisyFolder)
    }

    static func ranked(_ found: [FoundItem], query: String, home: String, now: Date = Date()) -> [FoundItem] {
        var seen = Set<String>()
        let words = words(fold(query))
        let kept = found.filter { !isNoise($0.path, home: home) && seen.insert($0.path).inserted }
        let scored: [(item: FoundItem, score: Int, date: Date)] = kept.map { item in
            (item, score(item, words, now), item.modifiedAt ?? Date.distantPast)
        }
        let sorted = scored.sorted { a, b in a.score == b.score ? a.date > b.date : a.score > b.score }
        return sorted.prefix(limit).map { $0.item }
    }

    /// Deep search: the best names, then the texts, then the other names
    static func merged(_ named: [FoundItem], _ inside: [FoundItem]) -> [FoundItem] { named.prefix(bestNames) + inside + named.dropFirst(bestNames) }

    /// What was typed in full comes first. A command that may only look like it comes after the best names.
    static func merged(_ files: [FoundItem], first: [QuickAnswer], later: [QuickAnswer]) -> [FoundItem] {
        first.map { FoundItem($0) } + files.prefix(bestNames) + later.map { FoundItem($0) } + files.dropFirst(bestNames)
    }

    private static func score(_ item: FoundItem, _ words: [String], _ now: Date) -> Int {
        let name = fold(item.name), query = words.joined(separator: " ")
        let stem = (name as NSString).deletingPathExtension
        var score = 10
        if name == query || stem == query { score = 40 }
        else if name.hasPrefix(query) { score = 30 }
        else if words.allSatisfy({ word in name.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { $0.hasPrefix(word) } }) { score = 20 }
        if item.kind == .app { score += 15 }
        if let date = item.modifiedAt, item.kind != .app {
            let days = now.timeIntervalSince(date) / 86400
            score += days < 7 ? 8 : days < 30 ? 4 : 0
        }
        return score
    }

    static func shortFolder(_ path: String, home: String) -> String {
        let folder = (path as NSString).deletingLastPathComponent
        // where macOS really keeps Safari
        if folder.hasSuffix("/App/System/Applications") { return "/Applications" }
        return folder == home ? "~" : folder.hasPrefix(home + "/") ? "~" + folder.dropFirst(home.count) : folder
    }
}

/// Which of the two groups owns the selection, and where the arrows lead.
struct SearchGroupsState: Equatable {
    var filesFirst: Bool
    var hasWindows = false
    var fileCount = 0
    /// Whether Return opens the selected file rather than the selected window
    var isInFiles = false
    var selected = 0
    private var userChose = false

    init(filesFirst: Bool) { self.filesFirst = filesFirst }

    mutating func queryChanged() {
        userChose = false
        selected = 0
        settle()
    }

    /// The first group owns the selection, unless it is empty or the user already moved.
    mutating func settle() {
        selected = max(0, min(selected, fileCount - 1))
        if fileCount == 0 { isInFiles = false; return }
        if !hasWindows { isInFiles = true; return }
        if !userChose { isInFiles = filesFirst }
    }

    mutating func choose(file index: Int?) {
        userChose = true
        isInFiles = index != nil
        if let index { selected = index }
    }

    /// Returns false when the key is for the windows. `leavesWindows`: no row of tiles that way.
    mutating func move(down: Bool, leavesWindows: Bool, pageEnd: Int) -> Bool {
        guard isInFiles else {
            guard fileCount > 0, leavesWindows, down != filesFirst else { return false }
            choose(file: down ? 0 : min(pageEnd, fileCount - 1))
            return true
        }
        let next = selected + (down ? 1 : -1)
        if (0..<fileCount).contains(next) { choose(file: next) }
        else if hasWindows, down == filesFirst { choose(file: nil) }
        return true
    }
}
