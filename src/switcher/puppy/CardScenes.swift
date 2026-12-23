import Cocoa

/// The backgrounds in cards.txt, for `PetCard`. See `WardrobeSpecs.md`.
struct CardScenes {
    enum Stroke {
        case fill(CGPath, CGColor)
        case line(CGPath, CGColor, CGFloat)
    }

    struct Scene {
        let top: CGColor
        let bottom: CGColor
        let isDark: Bool
        let names: [String]
        var strokes = [Stroke]()
        var name: String { Wardrobe.localized(names) }
    }

    static let shared = CardScenes(Bundle.main.url(forResource: "cards", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
    private(set) var scenes = [Scene]()
    private var shapes = [String: [Stroke]]()

    init(_ text: String) {
        var shape: String?
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let words = line.split(separator: " ").map(String.init)
            switch words[0] {
            case "shape":
                shape = words[1]
                shapes[words[1]] = []
            case "card":
                shape = nil
                let names = line.split(separator: "|").dropFirst().map { $0.trimmingCharacters(in: .whitespaces) }
                scenes.append(Scene(top: Self.color(words[1]), bottom: Self.color(words[2]), isDark: words[3] == "dark", names: names))
            default:
                let strokes = strokes(words)
                if let shape { shapes[shape]! += strokes } else { scenes[scenes.count - 1].strokes += strokes }
            }
        }
    }

    private func strokes(_ words: [String]) -> [Stroke] {
        switch words[0] {
        case "put": return placed(shapes[words[1]]!, words.dropFirst(2).map { CGFloat(Double($0)!) })
        case "oval":
            let n = words.dropFirst(2).map { CGFloat(Double($0)!) }
            return [.fill(CGPath(ellipseIn: CGRect(x: n[0] - n[2], y: n[1] - n[3], width: n[2] * 2, height: n[3] * 2), transform: nil), Self.color(words[1]))]
        case "line": return [.line(Wardrobe.path(words.dropFirst(3), .identity), Self.color(words[1]), CGFloat(Double(words[2])!))]
        default: return [.fill(Wardrobe.path(words.dropFirst(2), .identity), Self.color(words[1]))]
        }
    }

    /// `at`: x, y, size, then maybe a turn in degrees and how visible it is.
    private func placed(_ strokes: [Stroke], _ at: [CGFloat]) -> [Stroke] {
        let turn = at.count > 3 ? at[3] * .pi / 180 : 0, visible = at.count > 4 ? at[4] / 100 : 1
        var place = CGAffineTransform(translationX: at[0], y: at[1]).rotated(by: turn).scaledBy(x: at[2], y: at[2])
        let faded = { (color: CGColor) in color.copy(alpha: color.alpha * visible)! }
        return strokes.map { stroke in
            switch stroke {
            case .fill(let path, let color): return .fill(path.copy(using: &place)!, faded(color))
            case .line(let path, let color, let width): return .line(path.copy(using: &place)!, faded(color), width * at[2])
            }
        }
    }

    /// FFFFFF, or FFFFFF/40 for 40% visible
    private static func color(_ word: String) -> CGColor {
        let parts = word.split(separator: "/")
        return Wardrobe.color(String(parts[0])).copy(alpha: parts.count > 1 ? CGFloat(Double(parts[1])!) / 100 : 1)!
    }
}
