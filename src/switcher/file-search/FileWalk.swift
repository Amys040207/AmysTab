import Cocoa
import UniformTypeIdentifiers

/// The names of the files on this Mac, kept in memory. `entries` belongs to the queue of `FileSearch`.
/// Not Spotlight: it can be off or stuck rebuilding, and then answers "nothing" instead of failing.
enum FileWalk {
    private struct Entry {
        let path: String
        let name: String
        let folded: String
        let isFolder: Bool
    }

    private static let queue = DispatchQueue(label: "fileWalk", qos: .userInitiated)
    private static let staysFresh = TimeInterval(3)
    private static let mostEntries = 400_000
    private static let mostMatches = 2000
    private static var entries = [Entry]()
    private static var readAt: Date?
    private static var kinds = [String: FoundKind]()

    static func find(_ query: String, _ kind: FoundKind?) -> [FoundItem] {
        if readAt == nil { keep(queue.sync(execute: read)) }
        let words = FileSearchResolver.words(FileSearchResolver.fold(query))
        return entries.lazy
            .filter { FileSearchResolver.matches($0.folded, words) && FileSearchResolver.isMeant($0.name, words) }
            .map { ($0, self.kind($0)) }
            .filter { kind == nil || $0.1 == kind }
            .prefix(mostMatches).map(item)
    }

    static func expire() { readAt = readAt.map { _ in .distantPast } }

    /// Reads the names again next to the searches, then tells which files have text to read.
    static func refresh(_ then: @escaping ([String]) -> Void) {
        if let readAt, Date().timeIntervalSince(readAt) < staysFresh { return }
        queue.async {
            let found = read()
            FileSearch.queue.async {
                keep(found)
                DispatchQueue.main.async { FileResults.foundMore() }
                then(found.filter { entry in
                    let type = (entry.name as NSString).pathExtension.lowercased()
                    return !entry.isFolder && (DeepReader.documents.contains(type) || DeepReader.pictures.contains(type))
                }.map { $0.path })
            }
        }
    }

    private static func keep(_ found: [Entry]) {
        entries = found
        readAt = Date()
    }

    static func item(_ path: String) -> FoundItem? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let entry = Entry(path: path, name: (path as NSString).lastPathComponent, folded: "", isFolder: false)
        return item(entry, kind(entry))
    }

    private static func read() -> [Entry] {
        var found = [Entry]()
        for root in ["/Applications", "/System/Applications", "/System/Cryptexes/App/System/Applications", NSHomeDirectory(), "/Users/Shared"] { walk(root, &found) }
        return found
    }

    private static func walk(_ root: String, _ entries: inout [Entry]) {
        let library = NSHomeDirectory() + "/Library"
        guard let files = FileManager.default.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return }
        for case let url as URL in files {
            guard entries.count < mostEntries else { return }
            let path = url.path, file = url.lastPathComponent
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isFolder, path == library || FileSearchResolver.isNoisyFolder(file) { files.skipDescendants() }
            if path == library { continue }
            let name = file.hasSuffix(".app") ? FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "") : file
            entries.append(Entry(path: path, name: name, folded: FileSearchResolver.fold(name), isFolder: isFolder))
        }
    }

    private static func kind(_ entry: Entry) -> FoundKind {
        let type = (entry.name as NSString).pathExtension.lowercased()
        if entry.path.hasSuffix(".app") { return .app }
        if entry.isFolder { return .folder }
        if let known = kinds[type] { return known }
        let kind = FoundKind(fileExtension: type)
        kinds[type] = kind
        return kind
    }

    private static func item(_ entry: Entry, _ kind: FoundKind) -> FoundItem {
        let facts = try? URL(fileURLWithPath: entry.path).resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .localizedTypeDescriptionKey])
        return FoundItem(path: entry.path, name: entry.name, kind: kind, modifiedAt: facts?.contentModificationDate,
            size: facts?.fileSize.map(Int64.init), typeName: facts?.localizedTypeDescription)
    }
}

private extension FoundKind {
    init(fileExtension: String) {
        guard let type = UTType(filenameExtension: fileExtension) else { self = .other; return }
        self.init(typeTree: [type.identifier] + type.supertypes.map { $0.identifier })
    }
}
