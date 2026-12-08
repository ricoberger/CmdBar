import Foundation
import Observation

/// Checks the GitHub Releases API for a newer published version of CmdBar.
@Observable
final class UpdateCheckService {
    struct AvailableUpdate: Equatable, Sendable {
        let latestVersion: String
        let currentVersion: String
        let releaseURL: URL
    }

    private(set) var availableUpdate: AvailableUpdate?
    private(set) var isChecking: Bool = false
    private(set) var lastCheckedUpToDate: Bool = false

    private var hasChecked = false

    private static let latestReleaseAPI = URL(
        string: "https://api.github.com/repos/ricoberger/CmdBar/releases/latest"
    )!

    var currentVersion: String {
        Self.currentAppVersion() ?? "1.0.0"
    }

    /// Performs the update check once per process lifetime unless `force` is `true`.
    func checkForUpdate(force: Bool = false) {
        if !force && hasChecked { return }
        guard !isChecking else { return }
        hasChecked = true
        isChecking = true
        lastCheckedUpToDate = false

        Task { [weak self] in
            await self?.runCheck()
        }
    }

    func resetForTesting() {
        hasChecked = false
        isChecking = false
        lastCheckedUpToDate = false
        availableUpdate = nil
    }

    func setAvailableUpdateForTesting(_ update: AvailableUpdate?) {
        availableUpdate = update
    }

    private func runCheck() async {
        defer { isChecking = false }

        guard let current = Self.currentAppVersion() else { return }

        do {
            var request = URLRequest(url: Self.latestReleaseAPI)
            request.setValue("CmdBar-macOS", forHTTPHeaderField: "User-Agent")
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 10

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return
            }

            let decoded = try JSONDecoder().decode(GitHubRelease.self, from: data)
            guard decoded.draft != true, decoded.prerelease != true else { return }

            if Self.isNewer(latest: decoded.tagName, current: current) {
                availableUpdate = AvailableUpdate(
                    latestVersion: decoded.tagName,
                    currentVersion: current,
                    releaseURL: decoded.htmlURL
                )
                lastCheckedUpToDate = false
            } else {
                availableUpdate = nil
                lastCheckedUpToDate = true
            }
        } catch {
            // Network errors fail silently for background update checks
        }
    }

    private static func currentAppVersion() -> String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    /// Returns `true` when `latest` represents a strictly newer version than `current`.
    nonisolated static func isNewer(latest: String, current: String) -> Bool {
        let l = normalize(latest)
        let c = normalize(current)

        let lParts = l.split(separator: ".").map(String.init)
        let cParts = c.split(separator: ".").map(String.init)
        let count = max(lParts.count, cParts.count)

        for i in 0..<count {
            let lp = i < lParts.count ? lParts[i] : "0"
            let cp = i < cParts.count ? cParts[i] : "0"
            if let li = Int(lp), let ci = Int(cp) {
                if li > ci { return true }
                if li < ci { return false }
            } else {
                if lp > cp { return true }
                if lp < cp { return false }
            }
        }
        return false
    }

    nonisolated private static func normalize(_ version: String) -> String {
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = trimmed.first, first == "v" || first == "V" {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }

    private struct GitHubRelease: Decodable {
        let tagName: String
        let htmlURL: URL
        let draft: Bool?
        let prerelease: Bool?

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case draft
            case prerelease
        }
    }
}
