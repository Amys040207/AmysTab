import Foundation

/// The texts found inside files, kept on this Mac so a search doesn't have to open them again. See `FileSearchSpecs.md`.
/// `records` belongs to the queue of `FileSearch`; reading files happens on its own queue.
enum DeepIndex {
    private struct Record {
        let path: String
        let modified: Int
        let offset: Int
        let folded: Int
        let plain: Int
        var line: String { [String(modified), String(offset), String(folded), String(plain), path].joined(separator: "\t") + "\n" }
    }

    /// Between 0 and 1 while files are being read. Main thread.
    private(set) static var progress: Double?
    private static let queue = DispatchQueue(label: "deepIndex", qos: .utility)
    private static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AmysTab/search", isDirectory: true)
    private static let texts = folder.appendingPathComponent("texts"), list = folder.appendingPathComponent("files"), busy = folder.appendingPathComponent("reading")
    private static let mostFiles = 20_000
    private static let mostFound = 40
    private static let rest = TimeInterval(600)
    private static var records = [String: Record]()
    private static var data = Data()
    private static var isLoaded = false
    private static var isReading = false
    private static var readAt: Date?

    // MARK: - Searching (on the queue of `FileSearch`)

    static func find(_ query: String, _ kind: FoundKind?, except known: Set<String>) -> [FoundItem] {
        load()
        let phrase = DeepText.squeeze(query)
        let folded = Data(DeepText.fold(phrase).utf8)
        guard phrase.count > 1, !records.isEmpty else { return [] }
        remap()
        var found = [FoundItem]()
        for record in records.values.filter({ $0.folded > 0 && !known.contains($0.path) && contains($0, folded) }).sorted(by: { $0.modified > $1.modified }) {
            let start = record.offset + record.folded
            guard start + record.plain <= data.count, let snippet = DeepText.find(phrase, in: String(decoding: data[start..<(start + record.plain)], as: UTF8.self)),
                  var item = FileWalk.item(record.path), kind == nil || item.kind == kind else { continue }
            item.snippet = snippet
            found.append(item)
            if found.count == mostFound { break }
        }
        return found
    }

    private static func contains(_ record: Record, _ wanted: Data) -> Bool {
        guard record.offset + record.folded <= data.count else { return false }
        return data.withUnsafeBytes { all in
            wanted.withUnsafeBytes { memmem(all.baseAddress! + record.offset, record.folded, $0.baseAddress!, $0.count) != nil }
        }
    }

    private static func remap() {
        let size = (try? FileManager.default.attributesOfItem(atPath: texts.path)[.size] as? Int) ?? 0
        if size != data.count { data = (try? Data(contentsOf: texts, options: .alwaysMapped)) ?? Data() }
    }

    private static func load() {
        guard !isLoaded else { return }
        isLoaded = true
        for line in ((try? String(contentsOf: list, encoding: .utf8)) ?? "").split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 4)
            guard parts.count == 5, let modified = Int(parts[0]), let offset = Int(parts[1]), let folded = Int(parts[2]), let plain = Int(parts[3]) else { continue }
            records[String(parts[4])] = Record(path: String(parts[4]), modified: modified, offset: offset, folded: folded, plain: plain)
        }
    }

    // MARK: - Reading

    /// Reads what is new or changed among `files`, documents first. Called on the queue of `FileSearch`.
    static func update(_ files: [String]) {
        guard !isReading, readAt.map({ Date().timeIntervalSince($0) > rest }) ?? true else { return }
        isReading = true
        load()
        let known = records.mapValues { $0.modified }
        queue.async {
            prepareFolder(files: Set(files))
            read(changed(files, known))
            FileSearch.queue.async { isReading = false; readAt = Date() }
            show(nil)
        }
    }

    private static func changed(_ files: [String], _ known: [String: Int]) -> [(path: String, modified: Int)] {
        let found: [(path: String, modified: Int, isPicture: Bool)] = files.compactMap { path in
            let isPicture = DeepReader.pictures.contains((path as NSString).pathExtension.lowercased())
            var facts = stat()
            // a file that is only in iCloud would have to be downloaded
            guard stat(path, &facts) == 0, facts.st_flags & UInt32(SF_DATALESS) == 0, facts.st_size <= DeepReader.largest, facts.st_size > (isPicture ? DeepReader.smallestPicture : 0) else { return nil }
            return (path, facts.st_mtimespec.tv_sec, isPicture)
        }
        let first = found.sorted { $0.isPicture == $1.isPicture ? $0.modified > $1.modified : !$0.isPicture }.prefix(mostFiles)
        return first.filter { known[$0.path] != $0.modified }.map { ($0.path, $0.modified) }
    }

    private static func read(_ files: [(path: String, modified: Int)]) {
        guard !files.isEmpty, let output = try? FileHandle(forWritingTo: texts), let names = try? FileHandle(forWritingTo: list) else { return }
        defer { try? output.close(); try? names.close() }
        _ = try? names.seekToEnd()
        for (index, file) in files.enumerated() {
            if ProcessInfo.processInfo.isLowPowerModeEnabled || !Preferences.searchDeep { return }
            if index % 25 == 0 { show(Double(index) / Double(files.count)) }
            autoreleasepool {
                // a file that crashes its reader is not opened a second time
                try? file.path.write(to: busy, atomically: false, encoding: .utf8)
                add(file.path, file.modified, DeepText.squeeze(DeepReader.text(URL(fileURLWithPath: file.path))), output, names)
            }
        }
        try? FileManager.default.removeItem(at: busy)
    }

    private static func add(_ path: String, _ modified: Int, _ text: String, _ output: FileHandle, _ names: FileHandle) {
        let folded = Data(DeepText.fold(text).utf8), plain = Data(text.utf8)
        guard !path.contains("\n"), let offset = try? output.seekToEnd() else { return }
        let record = Record(path: path, modified: modified, offset: Int(offset), folded: folded.count, plain: plain.count)
        guard (try? output.write(contentsOf: folded + plain)) != nil, (try? names.write(contentsOf: Data(record.line.utf8))) != nil else { return }
        FileSearch.queue.async { records[path] = record }
    }

    private static func show(_ share: Double?) {
        DispatchQueue.main.async { progress = share; FileResults.foundMore() }
    }

    /// Only this user may read it, and it stays out of backups. Starts over once most of it is about files that are gone.
    private static func prepareFolder(files: Set<String>) {
        let manager = FileManager.default
        var place = folder, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? place.setResourceValues(values)
        for file in [texts, list] where !manager.fileExists(atPath: file.path) { manager.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
        if let crashed = try? String(contentsOf: busy, encoding: .utf8), let names = try? FileHandle(forWritingTo: list) {
            var facts = stat()
            _ = stat(crashed, &facts)
            let record = Record(path: crashed, modified: facts.st_mtimespec.tv_sec, offset: 0, folded: 0, plain: 0)
            _ = try? names.seekToEnd()
            try? names.write(contentsOf: Data(record.line.utf8))
            FileSearch.queue.sync { records[crashed] = record }
            try? manager.removeItem(at: busy)
        }
        FileSearch.queue.sync { compact(files) }
    }

    private static func compact(_ files: Set<String>) {
        let kept = records.values.filter { files.contains($0.path) }.sorted { $0.offset < $1.offset }
        remap()
        let used = kept.reduce(0) { $0 + $1.folded + $1.plain }
        guard data.count > 20_000_000, used < data.count / 2 else { return }
        var all = Data(), lines = "", moved = [String: Record]()
        for record in kept where record.offset + record.folded + record.plain <= data.count {
            let new = Record(path: record.path, modified: record.modified, offset: all.count, folded: record.folded, plain: record.plain)
            all += data[record.offset..<(record.offset + record.folded + record.plain)]
            lines += new.line
            moved[record.path] = new
        }
        guard (try? all.write(to: texts, options: .atomic)) != nil, (try? lines.write(to: list, atomically: true, encoding: .utf8)) != nil else { return }
        for file in [texts, list] { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path) }
        records = moved
        data = Data()
    }
}
