import AppKit
import Foundation
import QuickLookThumbnailing
import UniformTypeIdentifiers

nonisolated struct FilePreviewDirectoryEntry: Identifiable, Hashable, Sendable {
    let name: String
    let path: String
    let isDirectory: Bool

    var id: String { path }
}

enum FilePreviewContent {
    case text(String, isTruncated: Bool)
    case image(NSImage)
    case directory(items: [FilePreviewDirectoryEntry], totalCount: Int)
    case unavailable(String)
}

struct FilePreviewData {
    let url: URL
    let fileName: String
    let displayPath: String
    let isDirectory: Bool
    let fileSize: Int64?
    let modifiedDate: Date?
    let typeDescription: String?
    let content: FilePreviewContent
}

nonisolated enum FilePreviewLoader {
    static let maxTextPreviewBytes = 64 * 1024
    static let maxDirectoryEntries = 40

    private static let knownTextExtensions: Set<String> = [
        "txt", "md", "markdown", "rst", "adoc", "org",
        "json", "jsonl", "yaml", "yml", "toml", "ini", "cfg", "conf", "env", "properties",
        "xml", "plist", "html", "htm", "css", "scss", "less", "svg",
        "swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "rs", "go", "py", "rb", "pl",
        "js", "jsx", "ts", "tsx", "mjs", "cjs", "java", "kt", "kts", "scala", "cs", "fs",
        "sh", "bash", "zsh", "fish", "ps1", "bat", "cmd", "awk", "sed",
        "sql", "graphql", "gql", "proto", "tf", "tfvars", "hcl", "nix", "lua", "r", "php",
        "ex", "exs", "erl", "hs", "ml", "clj", "dart", "zig", "nim", "v", "vue", "svelte",
        "csv", "tsv", "log", "diff", "patch", "gitignore", "gitattributes", "editorconfig",
        "dockerignore", "makefile", "dockerfile", "lock"
    ]

    private static let knownTextFilenames: Set<String> = [
        "makefile", "dockerfile", "jenkinsfile", "vagrantfile", "gemfile", "rakefile",
        "podfile", "brewfile", "procfile", "justfile", "license", "readme", "changelog",
        "authors", "contributors", "notice", "todo", "cmakelists.txt"
    ]

    static func load(url: URL, displayPath: String? = nil) async -> FilePreviewData {
        let resolvedDisplayPath = displayPath ?? Self.abbreviatePath(url.path)
        let fm = FileManager.default

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            return FilePreviewData(
                url: url,
                fileName: url.lastPathComponent,
                displayPath: resolvedDisplayPath,
                isDirectory: false,
                fileSize: nil,
                modifiedDate: nil,
                typeDescription: nil,
                content: .unavailable("File no longer exists.")
            )
        }

        let resourceValues = try? url.resourceValues(forKeys: [
            .isDirectoryKey,
            .isPackageKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .localizedTypeDescriptionKey,
            .contentTypeKey
        ])

        let isPackage = resourceValues?.isPackage ?? false
        let isDirectory = (resourceValues?.isDirectory ?? isDir.boolValue) && !isPackage
        let fileSize = resourceValues?.fileSize.map { Int64($0) }
        let modifiedDate = resourceValues?.contentModificationDate
        let typeDescription = resourceValues?.localizedTypeDescription
        let contentType = resourceValues?.contentType

        if isDirectory {
            let (entries, total) = Self.loadDirectoryEntries(at: url)
            return FilePreviewData(
                url: url,
                fileName: url.lastPathComponent,
                displayPath: resolvedDisplayPath,
                isDirectory: true,
                fileSize: nil,
                modifiedDate: modifiedDate,
                typeDescription: typeDescription ?? "Folder",
                content: .directory(items: entries, totalCount: total)
            )
        }

        // 1. Direct image files (except SVG which we prefer via Quick Look thumbnail or text)
        if let contentType, contentType.conforms(to: .image), contentType != .svg {
            if let image = NSImage(contentsOf: url) {
                return FilePreviewData(
                    url: url,
                    fileName: url.lastPathComponent,
                    displayPath: resolvedDisplayPath,
                    isDirectory: false,
                    fileSize: fileSize,
                    modifiedDate: modifiedDate,
                    typeDescription: typeDescription,
                    content: .image(image)
                )
            }
        }

        // 2. Text / source / config files (capped at 64 KB)
        if Self.shouldPreviewAsText(url: url, contentType: contentType) {
            if let (text, truncated) = Self.readUTF8Preview(at: url, maxBytes: maxTextPreviewBytes) {
                return FilePreviewData(
                    url: url,
                    fileName: url.lastPathComponent,
                    displayPath: resolvedDisplayPath,
                    isDirectory: false,
                    fileSize: fileSize,
                    modifiedDate: modifiedDate,
                    typeDescription: typeDescription,
                    content: .text(text, isTruncated: truncated)
                )
            }
        }

        // 3. Quick Look thumbnail (PDFs, Office docs, videos, packages, SVGs, etc.)
        if let thumbnail = await Self.generateQuickLookThumbnail(for: url) {
            return FilePreviewData(
                url: url,
                fileName: url.lastPathComponent,
                displayPath: resolvedDisplayPath,
                isDirectory: false,
                fileSize: fileSize,
                modifiedDate: modifiedDate,
                typeDescription: typeDescription,
                content: .image(thumbnail)
            )
        }

        // 4. Fallback: try reading as UTF-8 text if small and has no NUL bytes
        if let (text, truncated) = Self.readUTF8Preview(at: url, maxBytes: maxTextPreviewBytes) {
            return FilePreviewData(
                url: url,
                fileName: url.lastPathComponent,
                displayPath: resolvedDisplayPath,
                isDirectory: false,
                fileSize: fileSize,
                modifiedDate: modifiedDate,
                typeDescription: typeDescription,
                content: .text(text, isTruncated: truncated)
            )
        }

        return FilePreviewData(
            url: url,
            fileName: url.lastPathComponent,
            displayPath: resolvedDisplayPath,
            isDirectory: false,
            fileSize: fileSize,
            modifiedDate: modifiedDate,
            typeDescription: typeDescription,
            content: .unavailable("No preview available for this file type.")
        )
    }

    static func shouldPreviewAsText(url: URL, contentType: UTType?) -> Bool {
        let ext = url.pathExtension.lowercased()
        if !ext.isEmpty && knownTextExtensions.contains(ext) {
            return true
        }
        let lowerName = url.lastPathComponent.lowercased()
        if knownTextFilenames.contains(lowerName) {
            return true
        }
        if let contentType {
            if contentType.conforms(to: .text)
                || contentType.conforms(to: .sourceCode)
                || contentType.conforms(to: .json)
                || contentType.conforms(to: .xml)
                || contentType.conforms(to: .yaml)
                || contentType.conforms(to: .propertyList)
            {
                return true
            }
        }
        return false
    }

    static func readUTF8Preview(at url: URL, maxBytes: Int = maxTextPreviewBytes) -> (String, Bool)? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        guard let data = try? handle.read(upToCount: maxBytes + 1) else { return nil }
        if data.isEmpty {
            return ("", false)
        }

        // Reject binary files containing NUL bytes
        if data.prefix(8192).contains(0) {
            return nil
        }

        let isTruncated = data.count > maxBytes
        var slice = isTruncated ? Data(data.prefix(maxBytes)) : data

        // Trim incomplete trailing UTF-8 multibyte sequence when truncated
        if isTruncated {
            var trimCount = 0
            while !slice.isEmpty && trimCount < 4 {
                if String(data: slice, encoding: .utf8) != nil {
                    break
                }
                slice.removeLast()
                trimCount += 1
            }
        }

        guard let text = String(data: slice, encoding: .utf8) else {
            return nil
        }
        return (text, isTruncated)
    }

    static func loadDirectoryEntries(at url: URL) -> ([FilePreviewDirectoryEntry], Int) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], 0)
        }

        let sorted = urls.sorted { lhs, rhs in
            let lDir = (try? lhs.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
                .map { ($0.isDirectory ?? false) && !($0.isPackage ?? false) } ?? false
            let rDir = (try? rhs.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]))
                .map { ($0.isDirectory ?? false) && !($0.isPackage ?? false) } ?? false
            if lDir != rDir { return lDir }
            return lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending
        }

        let entries = sorted.prefix(maxDirectoryEntries).map { itemURL in
            let vals = try? itemURL.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            let isDir = (vals?.isDirectory ?? false) && !(vals?.isPackage ?? false)
            return FilePreviewDirectoryEntry(
                name: itemURL.lastPathComponent,
                path: itemURL.path,
                isDirectory: isDir
            )
        }
        return (entries, sorted.count)
    }

    private static func generateQuickLookThumbnail(for url: URL) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: 640, height: 640),
            scale: 2.0,
            representationTypes: .thumbnail
        )
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                continuation.resume(returning: representation?.nsImage)
            }
        }
    }

    private static func abbreviatePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
