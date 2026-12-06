import AppKit
import Foundation
import Observation

struct AppItem: Identifiable, Hashable {
    let id: String
    let name: String
    let url: URL
    let bundleIdentifier: String?
}

@Observable
final class AppLauncher {
    private(set) var apps: [AppItem] = []
    private var iconCache: [URL: NSImage] = [:]

    private static let searchDirectories: [URL] = {
        var dirs: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true),
            URL(fileURLWithPath: "/System/Library/CoreServices/Applications", isDirectory: true),
        ]
        let userApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        dirs.append(userApps)
        return dirs
    }()

    init() {
        refresh()
    }

    func refresh() {
        let found = Self.discoverApps(in: Self.searchDirectories)
        self.apps = found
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
