import XCTest

final class FileSearchResolverTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000_000)

    private func item(_ path: String, _ kind: FoundKind = .other, daysAgo: Double? = nil) -> FoundItem {
        FoundItem(path: path, name: (path as NSString).lastPathComponent, kind: kind, modifiedAt: daysAgo.map { now.addingTimeInterval(-$0 * 86400) })
    }

    private func ranked(_ items: [FoundItem], _ query: String) -> [String] {
        FileSearchResolver.ranked(items, query: query, home: "/Users/a", now: now).map { $0.name }
    }

    func testKinds() {
        XCTAssertEqual(FoundKind(typeTree: ["com.apple.application-bundle", "com.apple.application", "public.directory"]), .app)
        XCTAssertEqual(FoundKind(typeTree: ["public.jpeg", "public.image"]), .image)
        XCTAssertEqual(FoundKind(typeTree: ["com.adobe.pdf", "public.composite-content"]), .document)
        XCTAssertEqual(FoundKind(typeTree: ["public.zip-archive"]), .other)
    }

    func testNoiseIsLeftOut() {
        let noise = ["/Users/a/Library/x.txt", "/Users/a/.git/x", "/Users/a/web/node_modules/x", "/Applications/X.app/Contents/x", "/Users/a/.x"]
        noise.forEach { XCTAssertTrue(FileSearchResolver.isNoise($0, home: "/Users/a"), $0) }
        XCTAssertFalse(FileSearchResolver.isNoise("/Users/a/Desktop/x.txt", home: "/Users/a"))
        XCTAssertFalse(FileSearchResolver.isNoise("/Applications/X.app", home: "/Users/a"))
    }

    func testBetterMatchesComeFirst() {
        XCTAssertEqual(ranked([item("/a/my-dang.txt"), item("/a/Đăng.txt"), item("/a/lidang.txt"), item("/a/dang-script.txt")], "dang"),
            ["Đăng.txt", "dang-script.txt", "my-dang.txt", "lidang.txt"])
    }

    func testAppsAndRecentFilesGoUp() {
        XCTAssertEqual(ranked([item("/a/note old.txt"), item("/a/note new.txt", daysAgo: 1), item("/Applications/Notes.app", .app)], "note"),
            ["Notes.app", "note new.txt", "note old.txt"])
    }

    func testDeepSearchKeepsTheBestNamesFirst() {
        let named = (0..<6).map { item("/n/\($0)") }, inside = [item("/i")]
        XCTAssertEqual(FileSearchResolver.merged(named, inside).map { $0.path }, ["/n/0", "/n/1", "/n/2", "/n/3", "/i", "/n/4", "/n/5"])
    }

    func testTheSameFileShowsOnce() {
        XCTAssertEqual(ranked([item("/a/x"), item("/a/x")], "x"), ["x"])
    }

    func testEveryWordMustBeInTheName() {
        XCTAssertTrue(FileSearchResolver.matches(FileSearchResolver.fold("Báo cáo Đăng.docx"), ["dang", "bao"]))
        XCTAssertFalse(FileSearchResolver.matches("bao.docx", ["bao", "cao"]))
        XCTAssertFalse(FileSearchResolver.matches("bao.docx", []))
    }

    func testAMatchInAFileNameIsMeant() {
        let isMeant = { (query: String, name: String) in FileSearchResolver.isMeant(name, FileSearchResolver.words(FileSearchResolver.fold(query))) }
        for (query, name) in [("abc", "abc.vim"), ("lab", "FaceLabController.swift"), ("con", "FaceLabController.swift"), ("reader", "PDFReader.swift"), ("dang", "BáoCáoĐăng.docx"),
            ("3", "baitap3.docx"), ("2024", "BaoCao2024.docx"), (".vim", "abc.vim"), ("port", "myreport.docx"), ("cáo báo", "Báo cáo.docx"), ("179", "1790617496914_0c9c619aa2eb5ae1686.jpg")] {
            XCTAssertTrue(isMeant(query, name), "\(query) in \(name)")
        }
        for (query, name) in [("abc", "FaceLabController.swift"), ("abc", "z4802102352809_51097bcfe8089dabcae689a27e.jpg"), ("abc", "1790616366394_ecb06a415d1abcca80c.jpg"), ("abcc", "ecb06a415d1abcca80c.jpg"), ("abc", "a"), ("", "")] {
            XCTAssertFalse(isMeant(query, name) && !query.isEmpty, "\(query) in \(name)")
        }
    }

    func testOnlyPlainTextGetsAGlance() {
        XCTAssertEqual(DeepText.glance(Data("\n\nmột\r\n\thai\n".utf8)), "một\n    hai")
        XCTAssertEqual(DeepText.glance(Data("một".utf8).dropLast(2)), "m")
        XCTAssertNil(DeepText.glance(Data([0x50, 0x4B, 0, 1])))
        XCTAssertNil(DeepText.glance(Data([0xC3, 0x28, 0x41, 0x42, 0x43, 0x44])))
        XCTAssertNil(DeepText.glance(Data("%PDF-1.7".utf8)))
        XCTAssertNil(DeepText.glance(Data(" \n ".utf8)))
    }

    func testShortFolder() {
        XCTAssertEqual(FileSearchResolver.shortFolder("/Users/a/Desktop/x", home: "/Users/a"), "~/Desktop")
        XCTAssertEqual(FileSearchResolver.shortFolder("/Users/a/x", home: "/Users/a"), "~")
        XCTAssertEqual(FileSearchResolver.shortFolder("/Users/ab/x", home: "/Users/a"), "/Users/ab")
        XCTAssertEqual(FileSearchResolver.shortFolder("/System/Cryptexes/App/System/Applications/Safari.app", home: "/Users/a"), "/Applications")
    }

    // MARK: - Inside files

    func testAccentsCountOnceTheQueryHasSome() {
        let text = "Hôm nay đang mưa. Đăng ký ở đây"
        XCTAssertEqual(DeepText.find("đăng", in: text)?.match, "Đăng")
        XCTAssertEqual(DeepText.find("dang", in: text)?.match, "đang")
        XCTAssertNil(DeepText.find("đằng", in: text))
    }

    func testAMatchStartsAWord() {
        XCTAssertNil(DeepText.find("cat", in: "education"))
        XCTAssertEqual(DeepText.find("edu", in: "an education"), Snippet(before: "an ", match: "edu", after: "cation"))
    }

    func testTheSnippetStartsAtAWord() {
        let snippet = DeepText.find("đích", in: "một hai ba bốn năm sáu bảy tám chín mười đích rồi")!
        XCTAssertEqual(snippet, Snippet(before: "…sáu bảy tám chín mười ", match: "đích", after: " rồi"))
    }

    func testDecomposedTextIsFoundToo() {
        XCTAssertNotNil(DeepText.find("đăng", in: DeepText.squeeze("a\n\nđăng".decomposedStringWithCanonicalMapping)))
    }

    func testFoldingKeepsEveryPlace() {
        let text = "Đặng Ử ß ﬁ İ 🐶 x"
        XCTAssertEqual(DeepText.fold(text).utf16.count, text.utf16.count)
        XCTAssertTrue(DeepText.fold(text).hasPrefix("dang u"))
    }

    func testOfficeText() {
        XCTAssertEqual(DeepText.ofXml("<w:p><w:r><w:t>Đă</w:t></w:r><w:r><w:t>ng</w:t></w:r></w:p><w:p><w:t>A &amp; B</w:t></w:p>"), "Đăng A & B ")
    }

    // MARK: - The two groups

    private func state(filesFirst: Bool, windows: Bool = true, files: Int = 3) -> SearchGroupsState {
        var state = SearchGroupsState(filesFirst: filesFirst)
        state.hasWindows = windows
        state.fileCount = files
        state.queryChanged()
        return state
    }

    func testTheFirstGroupOwnsTheSelectionUnlessEmpty() {
        XCTAssertFalse(state(filesFirst: false).isInFiles)
        XCTAssertTrue(state(filesFirst: true).isInFiles)
        XCTAssertTrue(state(filesFirst: false, windows: false).isInFiles)
        XCTAssertFalse(state(filesFirst: true, files: 0).isInFiles)
    }

    func testLateResultsDontMoveAUserWhoChose() {
        var state = state(filesFirst: true)
        state.choose(file: nil)
        state.fileCount = 5
        state.settle()
        XCTAssertFalse(state.isInFiles)
    }

    func testArrowsCrossFromTheWindowsToTheFilesAndBack() {
        var state = state(filesFirst: false)
        XCTAssertFalse(state.move(down: true, leavesWindows: false, pageEnd: 6))
        XCTAssertFalse(state.move(down: false, leavesWindows: true, pageEnd: 6))
        XCTAssertTrue(state.move(down: true, leavesWindows: true, pageEnd: 6))
        XCTAssertTrue(state.isInFiles)
        XCTAssertEqual(state.selected, 0)
        XCTAssertTrue(state.move(down: false, leavesWindows: true, pageEnd: 6))
        XCTAssertFalse(state.isInFiles)
    }

    func testArrowsStopAtTheOuterEnd() {
        var state = state(filesFirst: false)
        state.choose(file: 2)
        XCTAssertTrue(state.move(down: true, leavesWindows: true, pageEnd: 6))
        XCTAssertEqual(state.selected, 2)
        XCTAssertTrue(state.isInFiles)
    }

    func testArrowsWithTheFilesFirst() {
        var state = state(filesFirst: true)
        state.choose(file: 2)
        XCTAssertTrue(state.move(down: true, leavesWindows: false, pageEnd: 6))
        XCTAssertFalse(state.isInFiles)
        XCTAssertTrue(state.move(down: false, leavesWindows: true, pageEnd: 1))
        XCTAssertEqual(state.selected, 1)
    }
}
