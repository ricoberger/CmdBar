import AppKit
import Foundation
import Observation

nonisolated enum ScriptIconColor: String, Codable, Equatable, Sendable {
    case red
    case orange
    case yellow
    case green
    case blue
    case purple
    case gray
}

nonisolated struct ScriptAction: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Equatable, Sendable {
        case open
        case copy
        case run
    }

    let type: Kind
    let label: String?
    let target: String?
    let text: String?
    let command: [String]?

    init(
        type: Kind,
        label: String? = nil,
        target: String? = nil,
        text: String? = nil,
        command: [String]? = nil
    ) {
        self.type = type
        self.label = label
        self.target = target
        self.text = text
        self.command = command
    }

    var displayLabel: String {
        if let label = label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty {
            return label
        }
        switch type {
        case .open: return "Open"
        case .copy: return "Copy"
        case .run: return "Run"
        }
    }
}

nonisolated enum ScriptFilterMode: String, Codable, Equatable, Sendable {
    case client
    case script
}

nonisolated struct ScriptFilter: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let title: String
    let isAll: Bool

    init(id: String, title: String, isAll: Bool = false) {
        self.id = id
        self.title = title
        self.isAll = isAll
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case isAll = "all"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawID = try container.decode(String.self, forKey: .id)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = rawID
        self.title = (rawTitle?.isEmpty == false ? rawTitle! : rawID)
        self.isAll = try container.decodeIfPresent(Bool.self, forKey: .isAll) ?? false
    }
}

nonisolated struct ScriptItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String?
    let iconColor: ScriptIconColor?
    let badge: String?
    let keywords: [String]
    let filters: [String]
    let preview: String?
    let action: ScriptAction?
    let secondaryAction: ScriptAction?

    init(
        id: String,
        title: String,
        subtitle: String,
        icon: String?,
        iconColor: ScriptIconColor?,
        badge: String?,
        keywords: [String],
        filters: [String] = [],
        preview: String? = nil,
        action: ScriptAction?,
        secondaryAction: ScriptAction?
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.iconColor = iconColor
        self.badge = badge
        self.keywords = keywords
        self.filters = filters
        self.preview = preview
        self.action = action
        self.secondaryAction = secondaryAction
    }
}

nonisolated enum ScriptFormFieldType: String, Codable, Equatable, Sendable {
    case text
    case textarea
    case select
    case toggle
    case datetime
}

nonisolated struct ScriptFormOption: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let title: String

    init(id: String, title: String) {
        self.id = id
        self.title = title
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawID = try container.decode(String.self, forKey: .id)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = rawID
        self.title = (rawTitle?.isEmpty == false ? rawTitle! : rawID)
    }
}

nonisolated enum ScriptFormDefaultValue: Equatable, Sendable {
    case string(String)
    case bool(Bool)
}

nonisolated struct ScriptFormField: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let type: ScriptFormFieldType
    let placeholder: String?
    let defaultValue: ScriptFormDefaultValue?
    let options: [ScriptFormOption]

    init(
        id: String,
        label: String,
        type: ScriptFormFieldType,
        placeholder: String? = nil,
        defaultValue: ScriptFormDefaultValue? = nil,
        options: [ScriptFormOption] = []
    ) {
        self.id = id
        self.label = label
        self.type = type
        self.placeholder = placeholder
        self.defaultValue = defaultValue
        self.options = options
    }
}

nonisolated struct ScriptForm: Equatable, Sendable {
    let title: String?
    let submitLabel: String
    let command: [String]
    let fields: [ScriptFormField]

    init(
        title: String? = nil,
        submitLabel: String = "Create",
        command: [String],
        fields: [ScriptFormField]
    ) {
        self.title = title
        self.submitLabel = submitLabel
        self.command = command
        self.fields = fields
    }
}

nonisolated enum ScriptFormSubmitResult: Equatable, Sendable {
    case success
    case failure(String)
}

nonisolated struct ScriptResponse: Equatable, Sendable {
    let items: [ScriptItem]
    let filters: [ScriptFilter]
    let filterMode: ScriptFilterMode
    let selectedFilter: String?
    let form: ScriptForm?

    init(
        items: [ScriptItem],
        filters: [ScriptFilter] = [],
        filterMode: ScriptFilterMode = .client,
        selectedFilter: String? = nil,
        form: ScriptForm? = nil
    ) {
        self.items = items
        self.filters = filters
        self.filterMode = filterMode
        self.selectedFilter = selectedFilter
        self.form = form
    }
}

nonisolated struct ScriptSource: Identifiable, Equatable, Sendable {
    let id: String
    let url: URL
    let title: String
    let subtitle: String
    let symbolName: String
    let keywords: [String]
    let showInMenuBar: Bool
    let aiInstructions: String?

    init(
        id: String,
        url: URL,
        title: String,
        subtitle: String,
        symbolName: String,
        keywords: [String],
        showInMenuBar: Bool = false,
        aiInstructions: String? = nil
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.keywords = keywords
        self.showInMenuBar = showInMenuBar
        self.aiInstructions = aiInstructions
    }

    var displayTitle: String {
        "Script: \(title)"
    }

    var searchPlaceholder: String {
        "Search \(title)…"
    }
}

nonisolated enum ScriptRunResult: Equatable, Sendable {
    case success(ScriptResponse)
    case failure(String)
}

private nonisolated struct RawScriptItem: Decodable {
    let id: String?
    let title: String
    let subtitle: String?
    let icon: String?
    let iconColor: String?
    let badge: String?
    let keywords: [String]?
    let filter: String?
    let filters: [String]?
    let preview: String?
    let action: ScriptAction?
    let secondaryAction: ScriptAction?
}

private nonisolated struct RawScriptFormField: Decodable {
    let id: String
    let label: String?
    let type: ScriptFormFieldType
    let placeholder: String?
    let defaultValue: ScriptFormDefaultValue?
    let options: [ScriptFormOption]?

    private enum CodingKeys: String, CodingKey {
        case id, label, type, placeholder, defaultValue, options
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.label = try container.decodeIfPresent(String.self, forKey: .label)
        self.type = try container.decode(ScriptFormFieldType.self, forKey: .type)
        self.placeholder = try container.decodeIfPresent(String.self, forKey: .placeholder)
        self.options = try container.decodeIfPresent([ScriptFormOption].self, forKey: .options)
        if let boolVal = try? container.decodeIfPresent(Bool.self, forKey: .defaultValue) {
            self.defaultValue = .bool(boolVal)
        } else if let strVal = try? container.decodeIfPresent(String.self, forKey: .defaultValue) {
            self.defaultValue = .string(strVal)
        } else {
            self.defaultValue = nil
        }
    }
}

private nonisolated struct RawScriptForm: Decodable {
    let title: String?
    let submitLabel: String?
    let command: [String]
    let fields: [RawScriptFormField]
}

private nonisolated struct RawScriptResponse: Decodable {
    let filters: [ScriptFilter]?
    let filterMode: ScriptFilterMode?
    let selectedFilter: String?
    let form: RawScriptForm?
    let items: [RawScriptItem]
}

@Observable
final class Scripts {
    private(set) var directoryPath: String
    private(set) var sources: [ScriptSource] = []

    var onSourcesUpdated: (() -> Void)?

    private let envCache = ShellEnvironmentCache()

    static var defaultDirectoryPath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/cmdbar/scripts")
            .path
    }

    init(directoryPath: String = Scripts.defaultDirectoryPath, scanOnInit: Bool = true) {
        self.directoryPath = Self.expandPath(directoryPath)
        if scanOnInit {
            refresh()
        }
    }

    func updateDirectoryPath(_ newPath: String) {
        directoryPath = Self.expandPath(newPath)
        refresh()
    }

    func refresh() {
        envCache.invalidate()
        sources = Self.discoverScripts(in: directoryPath)
        onSourcesUpdated?()
    }

    func run(
        _ source: ScriptSource,
        refresh: Bool = false,
        filter: String? = nil,
        timeout: TimeInterval = 30
    ) async -> ScriptRunResult {
        let envCache = self.envCache
        return await Self.executeScript(
            source: source,
            refresh: refresh,
            filter: filter,
            timeout: timeout,
            envCache: envCache
        )
    }

    func submitForm(
        command: [String],
        payload: Data,
        timeout: TimeInterval = 30
    ) async -> ScriptFormSubmitResult {
        let envCache = self.envCache
        return await Self.executeFormCommand(
            command: command,
            payload: payload,
            timeout: timeout,
            envCache: envCache
        )
    }

    func runCommand(_ command: [String]) {
        guard !command.isEmpty else { return }
        let envCache = self.envCache
        DispatchQueue.global(qos: .userInitiated).async {
            let env = envCache.resolve()
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = command
            process.environment = env
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try? process.run()
        }
    }

    func openTarget(_ target: String) {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let url = URL(string: trimmed), let scheme = url.scheme, !scheme.isEmpty {
            NSWorkspace.shared.open(url)
        } else {
            let expanded = Self.expandPath(trimmed)
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
        }
    }

    // MARK: - Discovery & Metadata Parsing

    nonisolated static func expandPath(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return defaultDirectoryPath }
        return (trimmed as NSString).expandingTildeInPath
    }

    nonisolated static func discoverScripts(in directoryPath: String) -> [ScriptSource] {
        let expanded = expandPath(directoryPath)
        let dirURL = URL(fileURLWithPath: expanded, isDirectory: true)
        let fm = FileManager.default

        guard let contents = try? fm.contentsOfDirectory(
            at: dirURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var found: [ScriptSource] = []
        for url in contents {
            let resolvedPath = url.resolvingSymlinksInPath().path
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: resolvedPath, isDirectory: &isDir), !isDir.boolValue else {
                continue
            }
            guard fm.isExecutableFile(atPath: url.path) else {
                continue
            }

            let filename = url.lastPathComponent
            let header = readHeaderPrefix(of: url)
            let source = parseMetadata(from: header, filename: filename, url: url)
            found.append(source)
        }

        found.sort {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
        return found
    }

    nonisolated static func parseMetadata(from content: String, filename: String, url: URL) -> ScriptSource {
        var title: String?
        var subtitle: String?
        var icon: String?
        var keywords: [String] = []
        var showInMenuBar = false
        var aiLines: [String] = []

        let lines = content.components(separatedBy: .newlines).prefix(40)
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            let commentBody: String
            if trimmed.hasPrefix("#") {
                commentBody = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            } else if trimmed.hasPrefix("//") {
                commentBody = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else {
                continue
            }

            guard commentBody.hasPrefix("@cmdbar.") else { continue }
            let rest = String(commentBody.dropFirst("@cmdbar.".count))

            let keyEnd = rest.firstIndex(where: { $0.isWhitespace || $0 == ":" }) ?? rest.endIndex
            let key = String(rest[..<keyEnd]).lowercased()
            var value = String(rest[keyEnd...]).trimmingCharacters(in: .whitespaces)
            if value.hasPrefix(":") {
                value = String(value.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            guard !value.isEmpty else { continue }

            switch key {
            case "title":
                title = value
            case "subtitle":
                subtitle = value
            case "icon":
                icon = value
            case "keywords":
                keywords = value
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            case "menubar":
                showInMenuBar = ["true", "yes", "1"].contains(value.lowercased())
            case "ai":
                aiLines.append(value)
            default:
                break
            }
        }

        let resolvedTitle = title ?? filename
        let resolvedSubtitle = subtitle ?? abbreviateHome(url.path)
        let resolvedIcon = icon ?? "terminal"
        let resolvedAIInstructions = aiLines.isEmpty ? nil : aiLines.joined(separator: " ")

        return ScriptSource(
            id: filename,
            url: url,
            title: resolvedTitle,
            subtitle: resolvedSubtitle,
            symbolName: resolvedIcon,
            keywords: keywords,
            showInMenuBar: showInMenuBar,
            aiInstructions: resolvedAIInstructions
        )
    }

    nonisolated static func decodeResponse(from data: Data) throws -> ScriptResponse {
        let rawResponse = try JSONDecoder().decode(RawScriptResponse.self, from: data)

        var seenFilterIDs = Set<String>()
        var filters: [ScriptFilter] = []
        for filter in rawResponse.filters ?? [] {
            guard !filter.id.isEmpty, seenFilterIDs.insert(filter.id).inserted else { continue }
            filters.append(filter)
        }

        let items = rawResponse.items.enumerated().map { idx, raw in
            let itemID: String
            if let explicitID = raw.id?.trimmingCharacters(in: .whitespacesAndNewlines), !explicitID.isEmpty {
                itemID = explicitID
            } else {
                itemID = "\(idx)-\(raw.title)"
            }
            let color = raw.iconColor
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .flatMap(ScriptIconColor.init(rawValue:))

            var seenItemFilters = Set<String>()
            var itemFilters: [String] = []
            if let single = raw.filter?.trimmingCharacters(in: .whitespacesAndNewlines),
               !single.isEmpty,
               seenItemFilters.insert(single).inserted
            {
                itemFilters.append(single)
            }
            for f in raw.filters ?? [] {
                let trimmed = f.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty, seenItemFilters.insert(trimmed).inserted {
                    itemFilters.append(trimmed)
                }
            }

            let previewText: String? = {
                guard let rawPreview = raw.preview,
                      !rawPreview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                else { return nil }
                return rawPreview
            }()

            return ScriptItem(
                id: itemID,
                title: raw.title,
                subtitle: raw.subtitle ?? "",
                icon: raw.icon?.trimmingCharacters(in: .whitespacesAndNewlines),
                iconColor: color,
                badge: raw.badge?.trimmingCharacters(in: .whitespacesAndNewlines),
                keywords: raw.keywords ?? [],
                filters: itemFilters,
                preview: previewText,
                action: raw.action,
                secondaryAction: raw.secondaryAction
            )
        }

        let selectedFilter = rawResponse.selectedFilter?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedSelected = (selectedFilter?.isEmpty == false) ? selectedFilter : nil

        let form: ScriptForm?
        if let rawForm = rawResponse.form, !rawForm.command.isEmpty {
            var seenFieldIDs = Set<String>()
            var fields: [ScriptFormField] = []
            for rawField in rawForm.fields {
                let fieldID = rawField.id.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !fieldID.isEmpty, seenFieldIDs.insert(fieldID).inserted else { continue }
                let trimmedLabel = rawField.label?.trimmingCharacters(in: .whitespacesAndNewlines)
                let label = (trimmedLabel?.isEmpty == false) ? trimmedLabel! : fieldID
                let trimmedPlaceholder = rawField.placeholder?.trimmingCharacters(in: .whitespacesAndNewlines)
                let placeholder = (trimmedPlaceholder?.isEmpty == false) ? trimmedPlaceholder : nil

                var seenOptionIDs = Set<String>()
                var options: [ScriptFormOption] = []
                for opt in rawField.options ?? [] {
                    if seenOptionIDs.insert(opt.id).inserted {
                        options.append(opt)
                    }
                }

                fields.append(
                    ScriptFormField(
                        id: fieldID,
                        label: label,
                        type: rawField.type,
                        placeholder: placeholder,
                        defaultValue: rawField.defaultValue,
                        options: options
                    )
                )
            }

            if !fields.isEmpty {
                let trimmedTitle = rawForm.title?.trimmingCharacters(in: .whitespacesAndNewlines)
                let trimmedSubmit = rawForm.submitLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
                form = ScriptForm(
                    title: (trimmedTitle?.isEmpty == false) ? trimmedTitle : nil,
                    submitLabel: (trimmedSubmit?.isEmpty == false) ? trimmedSubmit! : "Create",
                    command: rawForm.command,
                    fields: fields
                )
            } else {
                form = nil
            }
        } else {
            form = nil
        }

        return ScriptResponse(
            items: items,
            filters: filters,
            filterMode: rawResponse.filterMode ?? .client,
            selectedFilter: normalizedSelected,
            form: form
        )
    }

    // MARK: - Process Execution

    private nonisolated static func executeScript(
        source: ScriptSource,
        refresh: Bool,
        filter: String?,
        timeout: TimeInterval,
        envCache: ShellEnvironmentCache
    ) async -> ScriptRunResult {
        let state = ProcessHolder()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    var env = envCache.resolve()
                    if refresh {
                        env["CMDBAR_REFRESH"] = "1"
                    }
                    if let filter = filter?.trimmingCharacters(in: .whitespacesAndNewlines), !filter.isEmpty {
                        env["CMDBAR_FILTER"] = filter
                    }

                    let process = Process()
                    process.executableURL = source.url
                    process.arguments = []
                    process.environment = env
                    process.standardInput = FileHandle.nullDevice

                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe

                    guard state.setProcessIfNotCancelled(process) else {
                        continuation.resume(returning: .failure("Cancelled"))
                        return
                    }

                    do {
                        try process.run()
                    } catch {
                        continuation.resume(returning: .failure("Failed to run \(source.title): \(error.localizedDescription)"))
                        return
                    }

                    let timeoutWork = DispatchWorkItem {
                        if process.isRunning {
                            state.markTimedOut()
                            process.terminate()
                        }
                    }
                    DispatchQueue.global(qos: .utility).asyncAfter(
                        deadline: .now() + timeout,
                        execute: timeoutWork
                    )

                    let ioGroup = DispatchGroup()
                    var stdoutData = Data()
                    var stderrData = Data()

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                        ioGroup.leave()
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                        ioGroup.leave()
                    }

                    process.waitUntilExit()
                    timeoutWork.cancel()
                    ioGroup.wait()

                    if state.isCancelled {
                        continuation.resume(returning: .failure("Cancelled"))
                        return
                    }

                    if state.didTimeOut {
                        continuation.resume(returning: .failure("Script timed out after \(Int(timeout))s."))
                        return
                    }

                    let status = process.terminationStatus
                    if status != 0 {
                        let errText = String(data: stderrData, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        let msg = errText.isEmpty ? "Script exited with status \(status)." : errText
                        continuation.resume(returning: .failure(msg))
                        return
                    }

                    if stdoutData.isEmpty {
                        continuation.resume(returning: .success(ScriptResponse(items: [])))
                        return
                    }

                    do {
                        let response = try decodeResponse(from: stdoutData)
                        continuation.resume(returning: .success(response))
                    } catch {
                        continuation.resume(returning: .failure("Invalid JSON output: \(error.localizedDescription)"))
                    }
                }
            }
        } onCancel: {
            state.cancel()
        }
    }

    private nonisolated static func executeFormCommand(
        command: [String],
        payload: Data,
        timeout: TimeInterval,
        envCache: ShellEnvironmentCache
    ) async -> ScriptFormSubmitResult {
        guard !command.isEmpty else {
            return .failure("Form command is empty.")
        }
        let state = ProcessHolder()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let env = envCache.resolve()
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                    process.arguments = command
                    process.environment = env

                    let stdinPipe = Pipe()
                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    process.standardInput = stdinPipe
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe

                    guard state.setProcessIfNotCancelled(process) else {
                        continuation.resume(returning: .failure("Cancelled"))
                        return
                    }

                    do {
                        try process.run()
                    } catch {
                        continuation.resume(returning: .failure("Failed to run form command: \(error.localizedDescription)"))
                        return
                    }

                    let timeoutWork = DispatchWorkItem {
                        if process.isRunning {
                            state.markTimedOut()
                            process.terminate()
                        }
                    }
                    DispatchQueue.global(qos: .utility).asyncAfter(
                        deadline: .now() + timeout,
                        execute: timeoutWork
                    )

                    DispatchQueue.global(qos: .userInitiated).async {
                        if !payload.isEmpty {
                            try? stdinPipe.fileHandleForWriting.write(contentsOf: payload)
                        }
                        try? stdinPipe.fileHandleForWriting.close()
                    }

                    let ioGroup = DispatchGroup()
                    var stderrData = Data()

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        _ = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                        ioGroup.leave()
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                        ioGroup.leave()
                    }

                    process.waitUntilExit()
                    timeoutWork.cancel()
                    ioGroup.wait()

                    if state.isCancelled {
                        continuation.resume(returning: .failure("Cancelled"))
                        return
                    }

                    if state.didTimeOut {
                        continuation.resume(returning: .failure("Form command timed out after \(Int(timeout))s."))
                        return
                    }

                    let status = process.terminationStatus
                    if status != 0 {
                        let errText = String(data: stderrData, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        let msg = errText.isEmpty ? "Command exited with status \(status)." : errText
                        continuation.resume(returning: .failure(msg))
                        return
                    }

                    continuation.resume(returning: .success)
                }
            }
        } onCancel: {
            state.cancel()
        }
    }

    private nonisolated static func readHeaderPrefix(of url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: 4096)) ?? Data()
        return String(data: data, encoding: .utf8) ?? ""
    }

    private nonisolated static func abbreviateHome(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

private nonisolated final class ProcessHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false
    private var timedOut = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    var didTimeOut: Bool {
        lock.lock()
        defer { lock.unlock() }
        return timedOut
    }

    func setProcessIfNotCancelled(_ process: Process) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if cancelled { return false }
        self.process = process
        return true
    }

    func markTimedOut() {
        lock.lock()
        defer { lock.unlock() }
        timedOut = true
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let proc = process
        lock.unlock()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }
}

nonisolated final class ShellEnvironmentCache: @unchecked Sendable {
    private let lock = NSLock()
    private var cached: [String: String]?

    func invalidate() {
        lock.lock()
        cached = nil
        lock.unlock()
    }

    func resolve() -> [String: String] {
        lock.lock()
        if let cached {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let resolved = Self.captureShellEnvironment()

        lock.lock()
        cached = resolved
        lock.unlock()
        return resolved
    }

    static func parseDelimitedNullEnv(_ data: Data, startMarker: String, endMarker: String) -> [String: String]? {
        let startBytes = Array(startMarker.utf8) + [0]
        let endBytes = Array(endMarker.utf8) + [0]
        let bytes = Array(data)

        guard let startRange = bytes.firstRange(of: startBytes),
              let endRange = bytes[startRange.upperBound...].firstRange(of: endBytes)
        else {
            return nil
        }

        let payload = bytes[startRange.upperBound..<endRange.lowerBound]
        var result: [String: String] = [:]
        var entryStart = payload.startIndex

        for idx in payload.indices where payload[idx] == 0 {
            if idx > entryStart, let entry = String(bytes: payload[entryStart..<idx], encoding: .utf8),
               let eq = entry.firstIndex(of: "=") {
                let key = String(entry[..<eq])
                let val = String(entry[entry.index(after: eq)...])
                if !key.isEmpty {
                    result[key] = val
                }
            }
            entryStart = payload.index(after: idx)
        }

        return result.isEmpty ? nil : result
    }

    private static func captureShellEnvironment() -> [String: String] {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"

        // Try login + interactive first so both .zprofile/.zshenv and .zshrc exports are captured,
        // then fall back to login-only if interactive takes too long or fails.
        if let env = runEnvCapture(shell: shell, flags: ["-l", "-i", "-c"], timeout: 5) {
            return env
        }
        if let env = runEnvCapture(shell: shell, flags: ["-l", "-c"], timeout: 5) {
            return env
        }

        var fallback = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extraPaths = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"]
        let currentPath = fallback["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        fallback["PATH"] = (extraPaths + [currentPath]).joined(separator: ":")
        return fallback
    }

    private static func runEnvCapture(shell: String, flags: [String], timeout: TimeInterval) -> [String: String]? {
        let startMarker = "__CMDBAR_ENV_START__"
        let endMarker = "__CMDBAR_ENV_END__"
        let command = "printf '\(startMarker)\\0'; env -0; printf '\(endMarker)\\0'"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = flags + [command]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        let stdoutPipe = Pipe()
        process.standardOutput = stdoutPipe

        do {
            try process.run()
        } catch {
            return nil
        }

        let timeoutWork = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout, execute: timeoutWork)

        let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeoutWork.cancel()

        guard process.terminationStatus == 0 else { return nil }
        return parseDelimitedNullEnv(data, startMarker: startMarker, endMarker: endMarker)
    }
}
