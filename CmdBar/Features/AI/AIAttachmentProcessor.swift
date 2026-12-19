import AppKit
import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

nonisolated enum AIAttachmentError: LocalizedError, Equatable, Sendable {
    case fileNotFound(String)
    case directoryNotSupported(String)
    case fileTooLarge(filename: String, maxMB: Int)
    case scannedPDFNotSupported(String)
    case emptyFile(String)
    case unsupportedFileType(String)
    case unreadableImage(String)
    case imageTooLargeAfterCompression(String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let name):
            return "\"\(name)\" could not be found."
        case .directoryNotSupported(let name):
            return "\"\(name)\" is a folder. Only individual files can be attached."
        case .fileTooLarge(let filename, let maxMB):
            return "\"\(filename)\" exceeds the \(maxMB) MB file size limit."
        case .scannedPDFNotSupported(let name):
            return "\"\(name)\" has no extractable text (scanned PDFs are not supported)."
        case .emptyFile(let name):
            return "\"\(name)\" is empty."
        case .unsupportedFileType(let name):
            return "\"\(name)\" is not a supported text, PDF, or image file."
        case .unreadableImage(let name):
            return "\"\(name)\" could not be decoded as an image."
        case .imageTooLargeAfterCompression(let name):
            return "\"\(name)\" is still too large after compression."
        }
    }
}

nonisolated enum AIAttachmentProcessor {
    static let maxRawFileBytes = 25 * 1024 * 1024 // 25 MB
    static let maxImagePixelDimension: CGFloat = 2048
    static let maxEncodedImageBytes = 4 * 1024 * 1024 // 4 MB
    static let maxExtractedTextCharacters = AIContextBudget.maxHTTPAttachmentTextCharacters

    private static let knownTextExtensions: Set<String> = [
        "txt", "md", "markdown", "rst", "org", "tex", "log", "csv", "tsv",
        "json", "jsonl", "ndjson", "yaml", "yml", "toml", "ini", "cfg", "conf", "env", "properties",
        "xml", "html", "htm", "xhtml", "css", "scss", "sass", "less", "svg",
        "swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "cxx",
        "py", "pyi", "rb", "go", "rs", "java", "kt", "kts", "scala", "cs", "fs", "php",
        "js", "mjs", "cjs", "jsx", "ts", "mts", "cts", "tsx", "vue", "svelte",
        "sh", "bash", "zsh", "fish", "ps1", "bat", "cmd",
        "sql", "graphql", "gql", "proto", "thrift",
        "tf", "tfvars", "hcl", "nix", "dockerfile", "makefile", "cmake", "gradle",
        "diff", "patch", "gitignore", "gitattributes", "editorconfig", "dockerignore",
    ]

    static func loadAttachment(
        from url: URL,
        maxTextCharacters: Int = maxExtractedTextCharacters
    ) throws -> AIChatAttachment {
        let filename = url.lastPathComponent.isEmpty ? "Attachment" : url.lastPathComponent

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw AIAttachmentError.fileNotFound(filename)
        }
        if isDir.boolValue {
            throw AIAttachmentError.directoryNotSupported(filename)
        }

        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = (attrs?[.size] as? NSNumber)?.intValue ?? 0
        if fileSize > maxRawFileBytes {
            throw AIAttachmentError.fileTooLarge(filename: filename, maxMB: maxRawFileBytes / (1024 * 1024))
        }

        let ext = url.pathExtension.lowercased()
        let contentType = resolvedContentType(for: url, ext: ext)

        if contentType?.conforms(to: .pdf) == true || ext == "pdf" {
            return try loadPDF(from: url, filename: filename, byteCount: fileSize, maxTextCharacters: maxTextCharacters)
        }

        if contentType?.conforms(to: .image) == true && ext != "svg" {
            guard let image = NSImage(contentsOf: url) else {
                throw AIAttachmentError.unreadableImage(filename)
            }
            return try encodeImage(image, filename: filename)
        }

        if contentType?.conforms(to: .rtf) == true || ext == "rtf" {
            return try loadRTF(from: url, filename: filename, byteCount: fileSize, maxTextCharacters: maxTextCharacters)
        }

        if isKnownTextType(contentType: contentType, ext: ext) {
            return try loadPlainText(
                from: url,
                filename: filename,
                mimeType: contentType?.preferredMIMEType ?? "text/plain",
                byteCount: fileSize,
                maxTextCharacters: maxTextCharacters
            )
        }

        // Fallback: allow extensionless or unrecognized UTF-8 text files (e.g. Dockerfile, Makefile, LICENSE)
        // while rejecting binary files that contain NUL bytes or invalid UTF-8.
        let data = try Data(contentsOf: url)
        if isLikelyPlainText(data), let text = String(data: data, encoding: .utf8) {
            return try makeTextAttachment(
                text: text,
                filename: filename,
                mimeType: "text/plain",
                byteCount: data.count,
                maxTextCharacters: maxTextCharacters
            )
        }

        throw AIAttachmentError.unsupportedFileType(filename)
    }

    static func encodeImage(_ image: NSImage, filename: String) throws -> AIChatAttachment {
        guard let sourceCGImage = extractCGImage(from: image) else {
            throw AIAttachmentError.unreadableImage(filename)
        }

        let hasAlpha = imageHasMeaningfulAlpha(sourceCGImage)
        let resized = downscaleIfNeeded(sourceCGImage, maxDimension: maxImagePixelDimension, preserveAlpha: hasAlpha)

        if hasAlpha, let pngData = encodeCGImage(resized, type: UTType.png.identifier, quality: nil),
           pngData.count <= maxEncodedImageBytes {
            return AIChatAttachment(
                kind: .image,
                filename: normalizedImageFilename(filename, ext: "png"),
                mimeType: "image/png",
                byteCount: pngData.count,
                imageData: pngData,
                wasTruncated: false
            )
        }

        // Encode opaque images (or oversized PNGs) as JPEG, stepping down quality if needed.
        let jpegSource = hasAlpha ? flattenOntoWhite(resized) : resized
        for quality in [0.85, 0.70, 0.55] {
            if let jpegData = encodeCGImage(jpegSource, type: UTType.jpeg.identifier, quality: quality),
               jpegData.count <= maxEncodedImageBytes {
                return AIChatAttachment(
                    kind: .image,
                    filename: normalizedImageFilename(filename, ext: "jpg"),
                    mimeType: "image/jpeg",
                    byteCount: jpegData.count,
                    imageData: jpegData,
                    wasTruncated: false
                )
            }
        }

        throw AIAttachmentError.imageTooLargeAfterCompression(filename)
    }

    /// Reads file URLs or an image from the pasteboard.
    /// Returns `nil` when the pasteboard only contains plain text so standard text paste proceeds normally.
    static func readPasteboardPayload(
        _ pasteboard: NSPasteboard = .general
    ) -> PasteboardAttachmentPayload? {
        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty {
            return .fileURLs(urls)
        }

        // If the pasteboard has an image and no plain text (e.g. screenshot or Copy Image),
        // treat Cmd+V as an image attachment.
        let plainText = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if plainText.isEmpty, let image = NSImage(pasteboard: pasteboard) {
            return .image(image, filename: "Pasted Image.png")
        }

        return nil
    }

    /// Enforces a total character budget across multiple text/PDF attachments in a single message.
    static func applyTotalTextBudget(
        to attachments: [AIChatAttachment],
        maxTotalCharacters: Int
    ) -> [AIChatAttachment] {
        var remaining = max(0, maxTotalCharacters)
        return attachments.map { attachment in
            guard attachment.kind == .text || attachment.kind == .pdf,
                  let text = attachment.extractedText
            else {
                return attachment
            }
            if text.count <= remaining {
                remaining -= text.count
                return attachment
            }
            var copy = attachment
            copy.extractedText = String(text.prefix(remaining))
            copy.wasTruncated = true
            remaining = 0
            return copy
        }
    }

    // MARK: - Private Helpers

    private static func resolvedContentType(for url: URL, ext: String) -> UTType? {
        if let values = try? url.resourceValues(forKeys: [.contentTypeKey]),
           let type = values.contentType {
            return type
        }
        if !ext.isEmpty {
            return UTType(filenameExtension: ext)
        }
        return nil
    }

    private static func isKnownTextType(contentType: UTType?, ext: String) -> Bool {
        if knownTextExtensions.contains(ext) {
            return true
        }
        guard let contentType else { return false }
        return contentType.conforms(to: .text)
            || contentType.conforms(to: .sourceCode)
            || contentType.conforms(to: .json)
            || contentType.conforms(to: .xml)
            || contentType.conforms(to: .yaml)
            || contentType.conforms(to: .propertyList)
            || contentType.conforms(to: .commaSeparatedText)
    }

    private static func isLikelyPlainText(_ data: Data) -> Bool {
        guard !data.isEmpty else { return false }
        let sampleCount = min(data.count, 8192)
        for byte in data.prefix(sampleCount) where byte == 0 {
            return false
        }
        return String(data: data, encoding: .utf8) != nil
    }

    private static func loadPlainText(
        from url: URL,
        filename: String,
        mimeType: String,
        byteCount: Int,
        maxTextCharacters: Int
    ) throws -> AIChatAttachment {
        let data = try Data(contentsOf: url)
        let text: String
        if let utf8 = String(data: data, encoding: .utf8) {
            text = utf8
        } else if let latin1 = String(data: data, encoding: .isoLatin1) {
            text = latin1
        } else {
            throw AIAttachmentError.unsupportedFileType(filename)
        }
        return try makeTextAttachment(
            text: text,
            filename: filename,
            mimeType: mimeType,
            byteCount: byteCount > 0 ? byteCount : data.count,
            maxTextCharacters: maxTextCharacters
        )
    }

    private static func loadRTF(
        from url: URL,
        filename: String,
        byteCount: Int,
        maxTextCharacters: Int
    ) throws -> AIChatAttachment {
        let data = try Data(contentsOf: url)
        guard let attributed = NSAttributedString(rtf: data, documentAttributes: nil) else {
            throw AIAttachmentError.unsupportedFileType(filename)
        }
        return try makeTextAttachment(
            text: attributed.string,
            filename: filename,
            mimeType: "application/rtf",
            byteCount: byteCount > 0 ? byteCount : data.count,
            maxTextCharacters: maxTextCharacters
        )
    }

    private static func loadPDF(
        from url: URL,
        filename: String,
        byteCount: Int,
        maxTextCharacters: Int
    ) throws -> AIChatAttachment {
        guard let document = PDFDocument(url: url) else {
            throw AIAttachmentError.unsupportedFileType(filename)
        }

        var parts: [String] = []
        var totalChars = 0
        var truncated = false
        let pageCount = document.pageCount

        for index in 0..<pageCount {
            guard let page = document.page(at: index),
                  let pageText = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !pageText.isEmpty
            else {
                continue
            }

            let prefix = pageCount > 1 ? "[Page \(index + 1)]\n" : ""
            let entry = prefix + pageText
            let separatorCost = parts.isEmpty ? 0 : 2

            if totalChars + separatorCost + entry.count > maxTextCharacters {
                let remaining = max(0, maxTextCharacters - totalChars - separatorCost)
                if remaining > 0 {
                    parts.append(String(entry.prefix(remaining)))
                }
                truncated = true
                break
            }

            parts.append(entry)
            totalChars += separatorCost + entry.count
        }

        let combined = parts.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !combined.isEmpty else {
            throw AIAttachmentError.scannedPDFNotSupported(filename)
        }

        return AIChatAttachment(
            kind: .pdf,
            filename: filename,
            mimeType: "application/pdf",
            byteCount: byteCount,
            extractedText: combined,
            imageData: nil,
            wasTruncated: truncated
        )
    }

    private static func makeTextAttachment(
        text: String,
        filename: String,
        mimeType: String,
        byteCount: Int,
        maxTextCharacters: Int
    ) throws -> AIChatAttachment {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AIAttachmentError.emptyFile(filename)
        }

        let wasTruncated = text.count > maxTextCharacters
        let boundedText = wasTruncated ? String(text.prefix(maxTextCharacters)) : text

        return AIChatAttachment(
            kind: .text,
            filename: filename,
            mimeType: mimeType,
            byteCount: byteCount,
            extractedText: boundedText,
            imageData: nil,
            wasTruncated: wasTruncated
        )
    }

    private static func extractCGImage(from image: NSImage) -> CGImage? {
        if let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff)
        else {
            return nil
        }
        return rep.cgImage
    }

    private static func downscaleIfNeeded(_ image: CGImage, maxDimension: CGFloat, preserveAlpha: Bool) -> CGImage {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let longest = max(width, height)
        guard longest > maxDimension, longest > 0 else { return image }

        let scale = maxDimension / longest
        let targetWidth = max(1, Int((width * scale).rounded()))
        let targetHeight = max(1, Int((height * scale).rounded()))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = preserveAlpha
            ? CGImageAlphaInfo.premultipliedLast.rawValue
            : CGImageAlphaInfo.noneSkipLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: targetWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return image
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        return context.makeImage() ?? image
    }

    private static func imageHasMeaningfulAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            return false
        default:
            return true
        }
    }

    private static func flattenOntoWhite(_ image: CGImage) -> CGImage {
        let width = image.width
        let height = image.height
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return image
        }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }

    private static func encodeCGImage(_ image: CGImage, type: String, quality: Double?) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type as CFString, 1, nil) else {
            return nil
        }
        var options: [CFString: Any] = [:]
        if let quality {
            options[kCGImageDestinationLossyCompressionQuality] = quality
        }
        CGImageDestinationAddImage(destination, image, options.isEmpty ? nil : options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return data as Data
    }

    private static func normalizedImageFilename(_ filename: String, ext: String) -> String {
        let trimmed = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Image.\(ext)" }
        return trimmed
    }
}

nonisolated enum PasteboardAttachmentPayload {
    case fileURLs([URL])
    case image(NSImage, filename: String)
}
