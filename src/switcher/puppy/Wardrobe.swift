import Cocoa

/// Which animal the app shows everywhere. See `WardrobeSpecs.md`.
enum Pet: String, CaseIterable {
    case dog, cat, seal, rabbit, hamster

    static var current: Pet { UserDefaults.standard.string(forKey: "pet").flatMap { Pet(rawValue: $0) } ?? .dog }
    static var isCat: Bool { current == .cat }
}

/// What the puppies can wear, and when. See `WardrobeSpecs.md`.
struct Wardrobe {
    enum Slot: String, CaseIterable { case hat, glasses, neck, outfit, back, toy, fur }

    enum Stroke {
        case fill(CGPath, CGColor)
        case line(CGPath, CGColor, CGFloat)

        var top: CGFloat { box.maxY }

        var box: CGRect {
            switch self {
            case .fill(let path, _): return path.boundingBoxOfPath
            case .line(let path, _, let width): return path.boundingBoxOfPath.insetBy(dx: -width / 2, dy: -width / 2)
            }
        }
    }

    struct Item {
        let id: String
        let slot: Slot
        let day: Int
        let group: String
        let names: [String]
        var strokes = [Stroke]()
        var coat = [CGColor]()
        /// It sits on one side of the puppy, and can go to the other one.
        var turns = false
        var name: String { Wardrobe.localized(names) }
    }

    /// Something to click in the wardrobe: one item, or a set worn together.
    struct Piece {
        let name: String
        let items: [String]
        let group: String
        /// The day the last of its items opens, 0 when they all are from the start.
        let day: Int
    }

    struct Holiday: Equatable {
        let id: String
        let from: String
        let to: String
        let items: [String]

        func includes(_ day: String) -> Bool {
            let day = String(day.suffix(from.count))
            return from <= to ? from <= day && day <= to : day >= from || day <= to
        }
    }

    static let shared = Bundle.main.url(forResource: "wardrobe", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map { Wardrobe($0) } ?? Wardrobe("")
    private(set) var items = [Item]()
    private(set) var holidays = [Holiday]()
    private var sets = [(id: String, group: String, items: [String], names: [String])]()
    private var groups = [String]()
    private var levels = [(day: Int, names: [String])]()
    private var seals = [(day: Int, coat: [CGColor])]()
    private var texts = [String: [String]]()

    init(_ text: String) {
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let words = line.split(separator: " ").map(String.init)
            let names = line.split(separator: "|").dropFirst().map { $0.trimmingCharacters(in: .whitespaces) }
            switch words[0] {
            case "item":
                guard let slot = Slot(rawValue: words[1]), let day = Int(words[3]) else { continue }
                items.append(Item(id: words[2], slot: slot, day: day, group: words[4], names: names))
                items[items.count - 1].turns = slot == .toy
            case "turns": items[items.count - 1].turns = true
            case "set": sets.append((words[1], words[2], words[3].components(separatedBy: ","), names))
            case "groups": groups = Array(words.dropFirst())
            case "level": levels.append((Int(words[1])!, names))
            case "seal": seals.append((Int(words[1])!, words.dropFirst(2).map { Self.color($0) }))
            case "text": texts[words[1]] = names
            case "holiday": holidays.append(Holiday(id: words[1], from: words[2], to: words[3], items: words[4].components(separatedBy: ",")))
            case "coat": items[items.count - 1].coat = words.dropFirst().map { Self.color($0) }
            default: items[items.count - 1].strokes += Self.strokes(words)
            }
        }
    }

    func text(_ key: String, _ values: Any...) -> String {
        values.enumerated().reduce(naming(Self.localized(texts[key] ?? [key, key]))) { $0.replacingOccurrences(of: "{\($1.offset)}", with: "\($1.element)") }
    }

    func level(_ day: Int) -> String { levels.last { $0.day <= day }.map { naming(Self.localized($0.names)) } ?? "" }

    /// How far the seal has grown, and its fur, muzzle and marks by then.
    func sealStage(_ day: Int) -> Int { max(0, (seals.lastIndex { $0.day <= day } ?? 0)) }

    func sealCoat(_ day: Int) -> [CGColor] { seals[sealStage(day)].coat }

    private func naming(_ text: String) -> String {
        guard text.contains("{"), let names = texts[Pet.current.rawValue] else { return text }
        let pet = Self.localized(names)
        return text.replacingOccurrences(of: "{pet}", with: pet).replacingOccurrences(of: "{Pet}", with: pet.prefix(1).uppercased() + pet.dropFirst())
    }

    static func localized(_ names: [String]) -> String { Bundle.main.preferredLocalizations.first == "vi" ? names[0] : names[1] }

    func item(_ id: String) -> Item? { items.first { $0.id == id } }

    func items(_ slot: Slot) -> [Item] { items.filter { $0.slot == slot }.sorted { $0.day < $1.day } }

    /// What they put on at night, by themselves
    var pajamas: [String] { sets.first { $0.id == "sleepy" }?.items ?? [] }

    var specials: [Item] { items.filter { $0.day > 0 } }

    /// One shelf of the wardrobe, or the full sets for nil, under the names of its groups. What opens later comes last.
    func shelves(_ slot: Slot?) -> [(title: String, pieces: [Piece])] {
        let pieces = slot.map { items($0).map { Piece(name: $0.name, items: [$0.id], group: $0.group, day: $0.day) } } ?? sets.map { set in
            Piece(name: Self.localized(set.names), items: set.items, group: set.group, day: set.items.compactMap { item($0)?.day }.max() ?? 0)
        }
        let shelves = groups.map { group in (title: text(group), pieces: pieces.filter { $0.group == group && $0.day == 0 }) }
        let special = (title: text(Pet.isCat ? "specialOpen" : "special"), pieces: pieces.filter { $0.day > 0 }.sorted { $0.day < $1.day })
        return (shelves + [special]).filter { !$0.pieces.isEmpty }
    }

    /// `day` is year-month-day.
    func holiday(on day: String) -> Holiday? { holidays.first { $0.includes(day) } }

    /// At most one item per slot: the new ones take the place of the old ones, or come off when all were worn already.
    func toggling(_ ids: [String], in outfit: [String]) -> [String] {
        let slots = ids.compactMap { item($0)?.slot }
        guard slots.count == ids.count else { return outfit }
        let others = outfit.filter { item($0).map { !slots.contains($0.slot) } ?? false }
        return ids.allSatisfy(outfit.contains) ? others : others + ids
    }

    private static func strokes(_ words: [String]) -> [Stroke] {
        let isDouble = words[0].hasSuffix("*"), color = color(words[1])
        let sides = isDouble ? [CGAffineTransform.identity, CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: PuppyLayout.canvas.width, ty: 0)] : [.identity]
        return sides.map { side in
            switch words[0].prefix(4) {
            case "oval":
                let n = words.dropFirst(2).map { CGFloat(Double($0)!) }
                var side = side
                return .fill(CGPath(ellipseIn: CGRect(x: n[0] - n[2], y: n[1] - n[3], width: n[2] * 2, height: n[3] * 2), transform: &side), color)
            case "line": return .line(path(words.dropFirst(3), side), color, CGFloat(Double(words[2])!))
            default: return .fill(path(words.dropFirst(2), side), color)
            }
        }
    }

    /// The part of SVG paths the file uses: absolute M, L, Q, C and Z.
    static func path(_ words: ArraySlice<String>, _ side: CGAffineTransform) -> CGPath {
        let path = CGMutablePath()
        var command = Character("M"), points = [CGPoint]()
        for var word in words {
            if let letter = word.first, letter.isLetter { command = letter; word.removeFirst() }
            if command == "Z" { path.closeSubpath(); continue }
            let xy = word.split(separator: ",").map { CGFloat(Double($0)!) }
            points.append(CGPoint(x: xy[0], y: xy[1]))
            switch (command, points.count) {
            case ("M", 1): path.move(to: points[0], transform: side)
            case ("L", 1): path.addLine(to: points[0], transform: side)
            case ("Q", 2): path.addQuadCurve(to: points[1], control: points[0], transform: side)
            case ("C", 3): path.addCurve(to: points[2], control1: points[0], control2: points[1], transform: side)
            default: continue
            }
            points = []
        }
        return path
    }

    static func color(_ hex: String) -> CGColor {
        let value = UInt32(hex.count == 6 ? hex + "FF" : hex, radix: 16)!
        let part = { (shift: UInt32) in CGFloat(value >> shift & 255) / 255 }
        return CGColor(srgbRed: part(24), green: part(16), blue: part(8), alpha: part(0))
    }
}
