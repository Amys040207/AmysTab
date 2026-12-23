import Foundation

/// Finds what is on this Mac by name, then by the text inside. Off the main thread; only the latest question gets an answer.
enum FileSearch {
    static let queue = DispatchQueue(label: "fileSearch", qos: .userInitiated)
    private static let pause = DispatchTimeInterval.milliseconds(70)
    private static var question = 0

    static func ask(_ query: String, _ kind: FoundKind?, isDeep: Bool, _ answer: @escaping ([FoundItem]) -> Void) {
        question += 1
        let id = question
        DispatchQueue.main.asyncAfter(deadline: .now() + pause) {
            guard id == question else { return }
            queue.async {
                let found = find(query, kind, isDeep)
                DispatchQueue.main.async { if id == question { answer(found) } }
            }
        }
    }

    static func cancel() { question += 1 }

    /// Looks for new files and, for the deep search, reads those whose text we don't know yet.
    static func prepare() {
        queue.async {
            FileWalk.refresh { files in if Preferences.searchDeep { DeepIndex.update(files) } }
        }
    }

    private static func find(_ query: String, _ kind: FoundKind?, _ isDeep: Bool) -> [FoundItem] {
        let named = FileSearchResolver.ranked(FileWalk.find(query, kind), query: query, home: NSHomeDirectory())
        return isDeep ? FileSearchResolver.merged(named, DeepIndex.find(query, kind, except: Set(named.map { $0.path }))) : named
    }
}
