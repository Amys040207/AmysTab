import Cocoa
import PDFKit
import Vision

/// Gets the text out of one file: what is written in a document, or what can be read on a picture.
enum DeepReader {
    static let documents: Set<String> = ["pdf", "docx", "xlsx", "pptx", "doc", "rtf", "txt", "md", "csv", "tsv"]
    static let pictures: Set<String> = ["png", "jpg", "jpeg", "heic", "webp", "tif", "tiff", "bmp"]
    static let largest = 60_000_000
    static let smallestPicture = 8_000
    private static let scannedPages = 5
    private static let languages: [String] = {
        let request = VNRecognizeTextRequest()
        let known = (try? request.supportedRecognitionLanguages()) ?? []
        let wanted = ["vi"] + Locale.preferredLanguages.map { String($0.prefix(2)) } + ["en"]
        var found = [String]()
        for language in wanted.compactMap({ code in known.first { $0.hasPrefix(code) } }) where !found.contains(language) { found.append(language) }
        return found
    }()

    static func text(_ url: URL) -> String {
        let type = url.pathExtension.lowercased()
        if pictures.contains(type) { return picture(url).map(read) ?? "" }
        switch type {
            case "pdf": return pdf(url)
            case "docx", "xlsx", "pptx": return office(url)
            case "doc", "rtf": return (try? NSAttributedString(url: url, options: [.documentType: type == "doc" ? NSAttributedString.DocumentType.docFormat : .rtf], documentAttributes: nil))?.string ?? ""
            default: return plain(url)
        }
    }

    /// How a text file starts, for the closer look. Those with a layout of their own have a better picture.
    static func glance(_ path: String) -> String? {
        let url = URL(fileURLWithPath: path), onlyInTheCloud = UInt32(SF_DATALESS)
        var facts = stat()
        guard !["pdf", "rtf", "html", "htm", "webarchive"].contains(url.pathExtension.lowercased()), stat(path, &facts) == 0, facts.st_mode & S_IFMT == S_IFREG, facts.st_flags & onlyInTheCloud == 0,
            let file = try? FileHandle(forReadingFrom: url), let data = try? file.read(upToCount: 6000) else { return nil }
        return DeepText.glance(data)
    }

    private static func plain(_ url: URL) -> String {
        guard let file = try? FileHandle(forReadingFrom: url), let data = try? file.read(upToCount: DeepText.longest * 4) else { return "" }
        return data.starts(with: [0xFF, 0xFE]) ? String(data: data, encoding: .utf16) ?? "" : String(decoding: data, as: UTF8.self)
    }

    private static func pdf(_ url: URL) -> String {
        guard let document = PDFDocument(url: url), !document.isLocked else { return "" }
        var text = ""
        for index in 0..<document.pageCount where text.utf16.count < DeepText.longest {
            autoreleasepool { text += (document.page(at: index)?.string ?? "") + "\n" }
        }
        guard text.filter({ $0.isLetter }).count < 20 else { return text }
        return (0..<min(scannedPages, document.pageCount)).compactMap { index in
            autoreleasepool {
                document.page(at: index)?.thumbnail(of: CGSize(width: 1600, height: 1600), for: .mediaBox).cgImage(forProposedRect: nil, context: nil, hints: nil).map(read)
            }
        }.joined(separator: "\n")
    }

    private static func office(_ url: URL) -> String {
        let unzip = Process(), output = Pipe()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzip.arguments = ["-p", url.path, "word/document.xml", "xl/sharedStrings.xml", "ppt/slides/slide*.xml"]
        unzip.standardOutput = output
        unzip.standardError = FileHandle.nullDevice
        guard (try? unzip.run()) != nil else { return "" }
        let data = (try? output.fileHandleForReading.read(upToCount: 8_000_000)) ?? Data()
        unzip.terminate()
        return DeepText.ofXml(String(decoding: data, as: UTF8.self))
    }

    private static func picture(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2200] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    private static func read(_ image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if !languages.isEmpty { request.recognitionLanguages = languages }
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
