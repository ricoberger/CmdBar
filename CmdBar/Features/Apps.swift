import AppKit
import Foundation
import Observation
import Security

nonisolated struct AppItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let url: URL
    let bundleIdentifier: String?

    var isSystemApp: Bool {
        url.standardizedFileURL.path.hasPrefix("/System/")
    }

    var isUninstallable: Bool {
        !isSystemApp
    }
}

nonisolated struct AppUninstallItem: Identifiable, Equatable, Sendable {
    let url: URL
    let displayPath: String
    let kind: String
    let sizeBytes: Int64
    var isSelected: Bool

    var id: String { url.standardizedFileURL.path }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

@Observable
final class Apps {
    private(set) var apps: [AppItem] = []
    private(set) var searchPaths: [String]
    private var iconCache: [URL: NSImage] = [:]

    init(searchPaths: [String] = SettingsStore.defaultAppSearchPaths) {
        self.searchPaths = searchPaths
        refresh()
    }

    func updateSearchPaths(_ paths: [String]) {
        self.searchPaths = paths
        refresh()
    }

    func refresh() {
        let dirs = searchPaths.map { path in
            let expanded = (path as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded, isDirectory: true)
        }
        self.apps = Self.discoverApps(in: dirs)
    }

    func icon(for app: AppItem) -> NSImage {
        if let cached = iconCache[app.url] {
            return cached
        }
        let image = NSWorkspace.shared.icon(forFile: app.url.path)
        image.size = NSSize(width: 28, height: 28)
        iconCache[app.url] = image
        return image
    }

    func launch(_ app: AppItem) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: app.url, configuration: config)
    }

    func scanUninstallItems(for app: AppItem) async -> [AppUninstallItem] {
        await Task.detached(priority: .userInitiated) {
            Self.findRelatedFiles(for: app)
        }.value
    }

    func moveToTrash(app: AppItem, items: [AppUninstallItem]) async -> Result<Int, Error> {
        let urls = items.filter(\.isSelected).map(\.url)
        guard !urls.isEmpty else { return .success(0) }

        if let bundleID = app.bundleIdentifier {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if !running.isEmpty {
                for instance in running {
                    instance.terminate()
                }
                try? await Task.sleep(for: .milliseconds(350))
            }
        }

        let result: Result<Int, Error> = await withCheckedContinuation { continuation in
            NSWorkspace.shared.recycle(urls) { newURLs, error in
                if let error {
                    continuation.resume(returning: .failure(error))
                } else {
                    continuation.resume(returning: .success(newURLs.count))
                }
            }
        }

        refresh()
        return result
    }

    nonisolated static func findRelatedFiles(
        for app: AppItem,
        libraryDirectory: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library", isDirectory: true),
        systemLibraryDirectory: URL? = URL(fileURLWithPath: "/Library", isDirectory: true),
        receiptsDirectory: URL? = URL(fileURLWithPath: "/var/db/receipts", isDirectory: true)
    ) -> [AppUninstallItem] {
        let fm = FileManager.default
        var seen = Set<String>()
        var items: [AppUninstallItem] = []

        func appendItem(url: URL, kind: String, selectedByDefault: Bool = true) {
            let standardized = url.standardizedFileURL
            let path = standardized.path
            guard !seen.contains(path), fm.fileExists(atPath: path) else { return }
            seen.insert(path)
            items.append(
                AppUninstallItem(
                    url: standardized,
                    displayPath: SettingsStore.abbreviateHomePath(path),
                    kind: kind,
                    sizeBytes: itemSizeBytes(at: standardized),
                    isSelected: selectedByDefault
                )
            )
        }

        // 1. The application bundle itself
        appendItem(url: app.url, kind: "Application")

        let metadata = collectBundleMetadata(for: app)
        let bundleIDs = metadata.bundleIDs
        let appGroups = metadata.appGroups
        let fileStem = app.url.deletingPathExtension().lastPathComponent
        let exactNames: Set<String> = Set(
            [app.name, fileStem]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { $0.count >= 3 }
        )
        let diagnosticNames = exactNames.union(metadata.helperNames)

        struct SearchSpec {
            let subpath: String
            let kind: String
            let matchExactName: Bool
            let matchPrefixedName: Bool
            let matchAppGroups: Bool
            let matchGroupContainer: Bool
            let selectedByDefault: Bool
        }

        let specs: [SearchSpec] = [
            SearchSpec(subpath: "Application Scripts", kind: "Application Scripts", matchExactName: false, matchPrefixedName: false, matchAppGroups: true, matchGroupContainer: true, selectedByDefault: true),
            SearchSpec(subpath: "Application Support", kind: "Application Support", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Application Support/CrashReporter", kind: "Crash Reporter", matchExactName: true, matchPrefixedName: true, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments", kind: "Recent Documents", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Caches", kind: "Caches", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Caches/com.apple.helpd/Generated", kind: "Help Cache", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Caches/SentryCrash", kind: "Caches", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Caches/com.crashlytics", kind: "Caches", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Containers", kind: "Container", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Cookies", kind: "Cookies", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Group Containers", kind: "Group Container", matchExactName: false, matchPrefixedName: false, matchAppGroups: true, matchGroupContainer: true, selectedByDefault: false),
            SearchSpec(subpath: "HTTPStorages", kind: "HTTP Storage", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Internet Plug-Ins", kind: "Internet Plug-In", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "LaunchAgents", kind: "Launch Agent", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Logs", kind: "Logs", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Logs/DiagnosticReports", kind: "Diagnostic Reports", matchExactName: true, matchPrefixedName: true, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "PreferencePanes", kind: "Preference Pane", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Preferences", kind: "Preferences", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Preferences/ByHost", kind: "Preferences", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Saved Application State", kind: "Saved State", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "Services", kind: "Services", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            SearchSpec(subpath: "WebKit", kind: "WebKit", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
        ]

        func scanDirectory(baseDir: URL, spec: SearchSpec) {
            let dir = baseDir.appendingPathComponent(spec.subpath, isDirectory: true)
            guard let entries = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                return
            }

            for entry in entries {
                let name = entry.lastPathComponent
                let lower = name.lowercased()
                let stem = entry.deletingPathExtension().lastPathComponent.lowercased()

                var matched = false
                for id in bundleIDs {
                    if lower == id || lower.hasPrefix(id + ".") || lower.hasPrefix(id + "-") {
                        matched = true
                        break
                    } else if spec.matchGroupContainer && (lower.hasSuffix("." + id) || lower.contains("." + id + ".")) {
                        matched = true
                        break
                    }
                }

                if !matched && spec.matchAppGroups {
                    for group in appGroups {
                        if lower == group || lower.hasPrefix(group + ".") {
                            matched = true
                            break
                        }
                    }
                }

                if !matched && spec.matchExactName && !exactNames.isEmpty {
                    if exactNames.contains(lower) || (entry.pathExtension.lowercased() == "plist" && exactNames.contains(stem)) {
                        matched = true
                    }
                }

                if !matched && spec.matchPrefixedName && !diagnosticNames.isEmpty {
                    for namePrefix in diagnosticNames where lower.hasPrefix(namePrefix + "_") || lower.hasPrefix(namePrefix + "-") {
                        matched = true
                        break
                    }
                }

                if matched {
                    appendItem(url: entry, kind: spec.kind, selectedByDefault: spec.selectedByDefault)
                }
            }
        }

        for spec in specs {
            scanDirectory(baseDir: libraryDirectory, spec: spec)
        }

        // System-wide /Library locations for .pkg-installed apps (e.g. TeamViewer, VPNs, helpers)
        if let systemLibraryDirectory {
            let systemSpecs: [SearchSpec] = [
                SearchSpec(subpath: "Application Support", kind: "Application Support", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Application Support/CrashReporter", kind: "Crash Reporter", matchExactName: true, matchPrefixedName: true, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Caches", kind: "Caches", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Internet Plug-Ins", kind: "Internet Plug-In", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "LaunchAgents", kind: "Launch Agent", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "LaunchDaemons", kind: "Launch Daemon", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Logs", kind: "Logs", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Logs/DiagnosticReports", kind: "Diagnostic Reports", matchExactName: true, matchPrefixedName: true, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "PreferencePanes", kind: "Preference Pane", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Preferences", kind: "Preferences", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "PrivilegedHelperTools", kind: "Privileged Helper", matchExactName: false, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
                SearchSpec(subpath: "Services", kind: "Services", matchExactName: true, matchPrefixedName: false, matchAppGroups: false, matchGroupContainer: false, selectedByDefault: true),
            ]
            for spec in systemSpecs {
                scanDirectory(baseDir: systemLibraryDirectory, spec: spec)
            }
        }

        // Installer package receipts in /var/db/receipts (.bom / .plist)
        if let receiptsDirectory,
           let entries = try? fm.contentsOfDirectory(
               at: receiptsDirectory,
               includingPropertiesForKeys: nil,
               options: [.skipsHiddenFiles]
           ) {
            let receiptBundleIDs = bundleIDs.filter { $0.split(separator: ".").count >= 3 }
            for entry in entries {
                let ext = entry.pathExtension.lowercased()
                guard ext == "bom" || ext == "plist" else { continue }
                let lower = entry.lastPathComponent.lowercased()
                if receiptBundleIDs.contains(where: { lower.hasPrefix($0) }) {
                    appendItem(url: entry, kind: "Installer Receipt", selectedByDefault: true)
                }
            }
        }

        return items
    }

    private nonisolated struct AppBundleMetadata {
        var bundleIDs = Set<String>()
        var appGroups = Set<String>()
        var helperNames = Set<String>()
    }

    private nonisolated static func collectBundleMetadata(for app: AppItem) -> AppBundleMetadata {
        let fm = FileManager.default
        var meta = AppBundleMetadata()

        func recordBundle(at url: URL, includeHelperName: Bool) {
            if let bid = Bundle(url: url)?.bundleIdentifier?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(),
               !bid.isEmpty {
                meta.bundleIDs.insert(bid)
            }
            if includeHelperName {
                let stem = url.deletingPathExtension().lastPathComponent
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                if stem.count >= 3 {
                    meta.helperNames.insert(stem)
                }
            }
            for group in applicationGroupsEntitlement(at: url) {
                meta.appGroups.insert(group)
            }
        }

        if let mainID = app.bundleIdentifier?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
           !mainID.isEmpty {
            meta.bundleIDs.insert(mainID)
        }
        recordBundle(at: app.url, includeHelperName: false)

        let embeddedDirs = [
            "Contents/PlugIns",
            "Contents/Library/LoginItems",
            "Contents/XPCServices",
            "Contents/Helpers",
        ]
        for subdir in embeddedDirs {
            let dir = app.url.appendingPathComponent(subdir, isDirectory: true)
            guard let children = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            for child in children {
                recordBundle(at: child, includeHelperName: true)
            }
        }

        // Also scan first-party embedded helper bundles under Contents/Frameworks
        // (e.g. Chromium helpers & GoogleUpdater), skipping third-party frameworks like Sparkle.
        let vendorPrefix: String? = {
            guard let mainID = app.bundleIdentifier?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            else { return nil }
            let parts = mainID.split(separator: ".")
            guard parts.count >= 2 else { return nil }
            return "\(parts[0]).\(parts[1])."
        }()

        let frameworksDir = app.url.appendingPathComponent("Contents/Frameworks", isDirectory: true)
        let helperExtensions: Set<String> = ["app", "appex", "xpc"]
        if let vendorPrefix,
           let enumerator = fm.enumerator(
               at: frameworksDir,
               includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
               options: [.skipsHiddenFiles],
               errorHandler: nil
           ) {
            for case let url as URL in enumerator {
                let vals = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                let isRealDir = vals?.isDirectory == true && vals?.isSymbolicLink != true
                let ext = url.pathExtension.lowercased()
                if helperExtensions.contains(ext) {
                    if let bid = Bundle(url: url)?.bundleIdentifier?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .lowercased(),
                       bid.hasPrefix(vendorPrefix) {
                        recordBundle(at: url, includeHelperName: true)
                    }
                    if isRealDir {
                        enumerator.skipDescendants()
                    }
                } else if isRealDir && (enumerator.level >= 5 || ext == "lproj" || url.lastPathComponent == "Resources") {
                    enumerator.skipDescendants()
                }
            }
        }

        return meta
    }

    private nonisolated static func applicationGroupsEntitlement(at bundleURL: URL) -> [String] {
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundleURL as CFURL, [], &staticCode) == errSecSuccess,
              let staticCode
        else {
            return []
        }

        var infoCF: CFDictionary?
        guard SecCodeCopySigningInformation(
            staticCode,
            SecCSFlags(rawValue: kSecCSSigningInformation),
            &infoCF
        ) == errSecSuccess,
              let info = infoCF as? [String: Any],
              let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else {
            return []
        }

        return groups
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }

    private nonisolated static func itemSizeBytes(at url: URL) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }

        if values.isDirectory != true {
            return Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }

        var total: Int64 = 0
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants],
            errorHandler: nil
        ) else {
            return 0
        }

        // For .app bundles (packages), descend into contents to measure true size.
        if url.pathExtension.lowercased() == "app" {
            guard let pkgEnum = fm.enumerator(
                at: url,
                includingPropertiesForKeys: Array(keys),
                options: [],
                errorHandler: nil
            ) else {
                return 0
            }
            for case let fileURL as URL in pkgEnum {
                if let fv = try? fileURL.resourceValues(forKeys: keys), fv.isDirectory != true {
                    total += Int64(fv.totalFileAllocatedSize ?? fv.fileSize ?? 0)
                }
            }
            return total
        }

        for case let fileURL as URL in enumerator {
            if let fv = try? fileURL.resourceValues(forKeys: keys), fv.isDirectory != true {
                total += Int64(fv.totalFileAllocatedSize ?? fv.fileSize ?? 0)
            }
        }
        return total
    }

    private static func discoverApps(in directories: [URL]) -> [AppItem] {
        let fm = FileManager.default
        var seenPaths = Set<String>()
        var results: [AppItem] = []

        func scan(directory: URL, depth: Int) {
            guard depth <= 2,
                  let contents = try? fm.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: [.isDirectoryKey, .isApplicationKey],
                    options: [.skipsHiddenFiles]
                  )
            else {
                return
            }

            for url in contents {
                let standardized = url.standardizedFileURL
                if standardized.pathExtension.lowercased() == "app" {
                    let path = standardized.path
                    guard !seenPaths.contains(path) else { continue }
                    seenPaths.insert(path)

                    let bundle = Bundle(url: standardized)
                    let displayName =
                        (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                        ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                        ?? standardized.deletingPathExtension().lastPathComponent
                    let bundleID = bundle?.bundleIdentifier

                    // Skip CmdBar itself
                    if bundleID == Bundle.main.bundleIdentifier {
                        continue
                    }

                    results.append(
                        AppItem(
                            id: path,
                            name: displayName,
                            url: standardized,
                            bundleIdentifier: bundleID
                        )
                    )
                } else if depth < 2 {
                    let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
                    if values?.isDirectory == true {
                        scan(directory: url, depth: depth + 1)
                    }
                }
            }
        }

        for dir in directories {
            scan(directory: dir, depth: 0)
        }

        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
