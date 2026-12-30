import AppKit
import EventKit
import Foundation
import SwiftUI

// MARK: - Timer Menu Bar Item

final class TimerMenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var openHeaderItems: [UUID: NSMenuItem] = [:]
    private let settings: SettingsStore
    private let timerManager: TimerManager
    private let onOpenTimer: () -> Void

    init(
        settings: SettingsStore,
        timerManager: TimerManager,
        onOpenTimer: @escaping () -> Void
    ) {
        self.settings = settings
        self.timerManager = timerManager
        self.onOpenTimer = onOpenTimer
        super.init()
    }

    func update() {
        guard settings.isCommandEnabled(.timer),
              settings.showTimerInMenuBar,
              let timer = timerManager.menuBarTimer
        else {
            removeStatusItem()
            return
        }

        let item = ensureStatusItem()
        guard let button = item.button else { return }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let text = timer.isPaused
            ? " ⏸ \(timer.formattedRemaining)"
            : " \(timer.formattedRemaining)"
        button.attributedTitle = NSAttributedString(
            string: text,
            attributes: [.font: font]
        )

        if !openHeaderItems.isEmpty {
            for active in timerManager.timers {
                if let header = openHeaderItems[active.id] {
                    header.title = "\(active.isPaused ? "⏸ " : "")\(active.displayTitle)"
                }
            }
        }
    }

    func removeStatusItem() {
        openHeaderItems.removeAll()
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium, scale: .medium)
            let image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Timer")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
        return item
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        openHeaderItems.removeAll()

        for (index, timer) in timerManager.timers.enumerated() {
            if index > 0 {
                menu.addItem(.separator())
            }

            let header = NSMenuItem(
                title: "\(timer.isPaused ? "⏸ " : "")\(timer.displayTitle)",
                action: nil,
                keyEquivalent: ""
            )
            header.isEnabled = false
            menu.addItem(header)
            openHeaderItems[timer.id] = header

            let toggleItem = NSMenuItem(
                title: timer.isPaused ? "Resume" : "Pause",
                action: #selector(handleTogglePause(_:)),
                keyEquivalent: ""
            )
            toggleItem.target = self
            toggleItem.representedObject = timer.id
            toggleItem.image = NSImage(
                systemSymbolName: timer.isPaused ? "play.circle" : "pause.circle",
                accessibilityDescription: nil
            )
            menu.addItem(toggleItem)

            let cancelItem = NSMenuItem(
                title: "Cancel",
                action: #selector(handleCancel(_:)),
                keyEquivalent: ""
            )
            cancelItem.target = self
            cancelItem.representedObject = timer.id
            cancelItem.image = NSImage(
                systemSymbolName: "xmark.circle",
                accessibilityDescription: nil
            )
            menu.addItem(cancelItem)
        }

        if !timerManager.timers.isEmpty {
            menu.addItem(.separator())
        }

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenTimer),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    func menuDidClose(_ menu: NSMenu) {
        openHeaderItems.removeAll()
    }

    @objc private func handleTogglePause(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        timerManager.togglePause(id: id)
    }

    @objc private func handleCancel(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        timerManager.cancelTimer(id: id)
    }

    @objc private func handleOpenTimer() {
        onOpenTimer()
    }
}

// MARK: - Keep Awake Menu Bar Item

final class KeepAwakeMenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var openHeaderItem: NSMenuItem?
    private let settings: SettingsStore
    private let keepAwakeManager: KeepAwakeManager
    private let onOpenKeepAwake: () -> Void

    init(
        settings: SettingsStore,
        keepAwakeManager: KeepAwakeManager,
        onOpenKeepAwake: @escaping () -> Void
    ) {
        self.settings = settings
        self.keepAwakeManager = keepAwakeManager
        self.onOpenKeepAwake = onOpenKeepAwake
        super.init()
    }

    func update() {
        guard settings.isCommandEnabled(.system),
              settings.showKeepAwakeInMenuBar,
              keepAwakeManager.isActive
        else {
            removeStatusItem()
            return
        }

        let item = ensureStatusItem()
        guard let button = item.button else { return }

        if let remaining = keepAwakeManager.formattedRemaining {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.attributedTitle = NSAttributedString(
                string: " \(remaining)",
                attributes: [.font: font]
            )
            button.imagePosition = .imageLeading
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.imagePosition = .imageOnly
        }

        openHeaderItem?.title = keepAwakeManager.formattedRemaining ?? "Indefinitely"
    }

    func removeStatusItem() {
        openHeaderItem = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium, scale: .medium)
            let image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Keep Awake")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
        return item
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(
            title: keepAwakeManager.formattedRemaining ?? "Indefinitely",
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)
        openHeaderItem = header

        let stopItem = NSMenuItem(
            title: "Stop",
            action: #selector(handleStop),
            keyEquivalent: ""
        )
        stopItem.target = self
        stopItem.image = NSImage(systemSymbolName: "stop.circle", accessibilityDescription: nil)
        menu.addItem(stopItem)

        if keepAwakeManager.endDate != nil {
            let extendItem = NSMenuItem(title: "Extend", action: nil, keyEquivalent: "")
            extendItem.image = NSImage(systemSymbolName: "plus.circle", accessibilityDescription: nil)
            let extendMenu = NSMenu()

            let extensions: [(String, TimeInterval)] = [
                ("+15 Minutes", 15 * 60),
                ("+30 Minutes", 30 * 60),
                ("+1 Hour", 60 * 60),
            ]
            for (title, seconds) in extensions {
                let item = NSMenuItem(
                    title: title,
                    action: #selector(handleExtend(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = seconds
                extendMenu.addItem(item)
            }

            extendMenu.addItem(.separator())

            let indefiniteItem = NSMenuItem(
                title: "Indefinitely",
                action: #selector(handleExtendIndefinitely),
                keyEquivalent: ""
            )
            indefiniteItem.target = self
            extendMenu.addItem(indefiniteItem)

            extendItem.submenu = extendMenu
            menu.addItem(extendItem)
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenKeepAwake),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    func menuDidClose(_ menu: NSMenu) {
        openHeaderItem = nil
    }

    @objc private func handleStop() {
        keepAwakeManager.stop()
    }

    @objc private func handleExtend(_ sender: NSMenuItem) {
        guard let seconds = sender.representedObject as? TimeInterval else { return }
        keepAwakeManager.extend(by: seconds)
    }

    @objc private func handleExtendIndefinitely() {
        keepAwakeManager.extend(by: nil)
    }

    @objc private func handleOpenKeepAwake() {
        onOpenKeepAwake()
    }
}

// MARK: - Script Menu Bar Items

final class ScriptMenuBarController {
    private let scripts: Scripts
    private let settings: SettingsStore
    private let clipboardStore: ClipboardStore
    private let clipboardMonitor: ClipboardMonitor
    private let onOpenScript: (String) -> Void

    private var itemsByID: [String: ScriptMenuBarItem] = [:]

    init(
        scripts: Scripts,
        settings: SettingsStore,
        clipboardStore: ClipboardStore,
        clipboardMonitor: ClipboardMonitor,
        onOpenScript: @escaping (String) -> Void
    ) {
        self.scripts = scripts
        self.settings = settings
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        self.onOpenScript = onOpenScript
    }

    func sync() {
        guard settings.isCommandEnabled(.scripts) else {
            stopAll()
            return
        }
        let enabledSources = scripts.sources.filter(\.showInMenuBar)
        let enabledIDs = Set(enabledSources.map(\.id))

        for (id, item) in itemsByID where !enabledIDs.contains(id) {
            item.tearDown()
            itemsByID.removeValue(forKey: id)
        }

        for source in enabledSources {
            if let existing = itemsByID[source.id] {
                existing.updateSource(source)
            } else {
                let item = ScriptMenuBarItem(
                    source: source,
                    scripts: scripts,
                    settings: settings,
                    clipboardStore: clipboardStore,
                    clipboardMonitor: clipboardMonitor,
                    onOpenScript: onOpenScript
                )
                itemsByID[source.id] = item
            }
        }
    }

    func stopAll() {
        for (_, item) in itemsByID {
            item.tearDown()
        }
        itemsByID.removeAll()
    }
}

private final class ScriptMenuBarItem: NSObject, NSMenuDelegate {
    private static let maxDisplayedItems = 25
    private static let menuRowWidth: CGFloat = 380
    private static let menuRowHeight: CGFloat = 42

    private var source: ScriptSource
    private let scripts: Scripts
    private let settings: SettingsStore
    private let clipboardStore: ClipboardStore
    private let clipboardMonitor: ClipboardMonitor
    private let onOpenScript: (String) -> Void

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var isMenuOpen = false

    private var currentItems: [ScriptItem]?
    private var errorMessage: String?
    private var isLoading = false
    private var runTask: Task<Void, Never>?

    init(
        source: ScriptSource,
        scripts: Scripts,
        settings: SettingsStore,
        clipboardStore: ClipboardStore,
        clipboardMonitor: ClipboardMonitor,
        onOpenScript: @escaping (String) -> Void
    ) {
        self.source = source
        self.scripts = scripts
        self.settings = settings
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        self.onOpenScript = onOpenScript
        super.init()

        menu.delegate = self
        setupStatusItem()
    }

    func updateSource(_ newSource: ScriptSource) {
        source = newSource
        updateButtonAppearance()
    }

    func tearDown() {
        runTask?.cancel()
        runTask = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = menu
        statusItem = item
        updateButtonAppearance()
    }

    private func updateButtonAppearance() {
        guard let button = statusItem?.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
        let image = (NSImage(systemSymbolName: source.symbolName, accessibilityDescription: source.title)
            ?? NSImage(systemSymbolName: "terminal", accessibilityDescription: source.title))?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
        button.title = ""
        button.toolTip = source.title
    }

    private func fetch() {
        runTask?.cancel()
        currentItems = nil
        errorMessage = nil
        isLoading = true
        if isMenuOpen {
            populateMenu()
        }

        let currentSource = source
        runTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.scripts.run(currentSource, refresh: false)
            guard !Task.isCancelled else { return }

            self.isLoading = false
            switch result {
            case .success(let response):
                self.currentItems = response.items
                self.errorMessage = nil
            case .failure(let message):
                self.errorMessage = message
            }
            if self.isMenuOpen {
                self.populateMenu()
            }
        }
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        fetch()
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
        runTask?.cancel()
        runTask = nil
        isLoading = false
    }

    private func populateMenu() {
        menu.removeAllItems()

        if isLoading {
            let loadingItem = NSMenuItem(
                title: "Loading \(source.title)…",
                action: nil,
                keyEquivalent: ""
            )
            loadingItem.isEnabled = false
            menu.addItem(loadingItem)
        } else if let errorMessage {
            let errorItem = NSMenuItem(
                title: Self.truncate(errorMessage, maxLength: 80),
                action: nil,
                keyEquivalent: ""
            )
            errorItem.isEnabled = false
            menu.addItem(errorItem)
        } else if let items = currentItems, !items.isEmpty {
            let visible = items.prefix(Self.maxDisplayedItems)
            for item in visible {
                menu.addItem(makeCustomMenuItem(for: item))
            }
        } else {
            let emptyItem = NSMenuItem(
                title: "No items",
                action: nil,
                keyEquivalent: ""
            )
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenInCmdBar),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    private func makeCustomMenuItem(for item: ScriptItem) -> NSMenuItem {
        let menuItem = NSMenuItem()
        let hostingView = NSHostingView(
            rootView: ScriptMenuItemRowView(
                item: item,
                fallbackSymbol: source.symbolName,
                onSelect: { [weak self] useSecondary in
                    guard let self else { return }
                    self.menu.cancelTracking()
                    self.executeItem(item, useSecondary: useSecondary)
                }
            )
        )
        hostingView.frame = NSRect(x: 0, y: 0, width: Self.menuRowWidth, height: Self.menuRowHeight)
        menuItem.view = hostingView
        return menuItem
    }

    private func executeItem(_ item: ScriptItem, useSecondary: Bool) {
        let chosen = (useSecondary ? item.secondaryAction : nil) ?? item.action
        guard let action = chosen else { return }

        switch action.type {
        case .open:
            guard let target = action.target, !target.isEmpty else { return }
            scripts.openTarget(target)
        case .copy:
            guard let text = action.text else { return }
            clipboardMonitor.copyToPasteboard(text, trackInHistory: true)
            clipboardStore.addText(
                text,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
        case .run:
            guard let command = action.command, !command.isEmpty else { return }
            scripts.runCommand(command)
        }
    }

    @objc private func handleOpenInCmdBar() {
        onOpenScript(source.id)
    }

    private static func truncate(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        return String(text.prefix(maxLength - 1)) + "…"
    }
}

private struct ScriptMenuItemRowView: View {
    let item: ScriptItem
    let fallbackSymbol: String
    let onSelect: (Bool) -> Void

    @State private var isHovered = false

    private var subtitleText: String {
        var parts: [String] = []
        if let badge = item.badge, !badge.isEmpty {
            parts.append(badge)
        }
        if !item.subtitle.isEmpty {
            parts.append(item.subtitle)
        }
        return parts.joined(separator: " · ")
    }

    private var iconForegroundColor: Color {
        guard let color = item.iconColor else { return .secondary }
        switch color {
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .purple: return .purple
        case .gray: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.icon ?? fallbackSymbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(iconForegroundColor)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if !subtitleText.isEmpty {
                    Text(subtitleText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.10) : .clear)
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            let useSecondary = NSEvent.modifierFlags.contains(.command)
            onSelect(useSecondary)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Calendar Menu Bar Item

final class CalendarMenuBarController: NSObject, NSMenuDelegate {
    private static let menuRowWidth: CGFloat = 320
    private static let menuRowHeight: CGFloat = 44

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private let settings: SettingsStore
    private let calendarManager: CalendarManager
    private let onOpenCalendar: () -> Void
    private var refreshTimer: Timer?
    private var eventStoreObserver: NSObjectProtocol?

    init(
        settings: SettingsStore,
        calendarManager: CalendarManager,
        onOpenCalendar: @escaping () -> Void
    ) {
        self.settings = settings
        self.calendarManager = calendarManager
        self.onOpenCalendar = onOpenCalendar
        super.init()
        menu.delegate = self
    }

    func update() {
        guard settings.isCommandEnabled(.calendar),
              settings.showCalendarInMenuBar
        else {
            removeStatusItem()
            return
        }

        ensureObservers()
        let item = ensureStatusItem()
        guard let button = item.button else { return }

        let now = Date()
        let todayEvents = calendarManager.fetchEvents(range: .today, now: now)

        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
        let image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Calendar")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
        button.attributedTitle = NSAttributedString(string: "")
        item.length = NSStatusItem.squareLength

        if let nextEvent = CalendarManager.menuBarEvent(from: todayEvents, now: now) {
            button.toolTip = "\(nextEvent.title) — \(nextEvent.formattedSubtitle(relativeTo: now, includeDay: false))"
        } else {
            button.toolTip = "Calendar"
        }
    }

    func removeStatusItem() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        if let eventStoreObserver {
            NotificationCenter.default.removeObserver(eventStoreObserver)
            self.eventStoreObserver = nil
        }
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = menu
        self.statusItem = item
        return item
    }

    private func ensureObservers() {
        if refreshTimer == nil {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.update()
                }
            }
        }
        if eventStoreObserver == nil {
            eventStoreObserver = NotificationCenter.default.addObserver(
                forName: .EKEventStoreChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.update()
                }
            }
        }
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let now = Date()
        if calendarManager.accessState != .authorized {
            let item = NSMenuItem(
                title: "Calendar access not granted",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else {
            let events = calendarManager.fetchEvents(range: settings.calendarRange, now: now)
            if events.isEmpty {
                let item = NSMenuItem(
                    title: "No events for \(settings.calendarRange.title.lowercased())",
                    action: nil,
                    keyEquivalent: ""
                )
                item.isEnabled = false
                menu.addItem(item)
            } else {
                var lastDayHeader: String?
                for event in events.prefix(25) {
                    let dayHeader = event.daySectionTitle(relativeTo: now)
                    if dayHeader != lastDayHeader {
                        if lastDayHeader != nil {
                            menu.addItem(.separator())
                        }
                        let headerItem = NSMenuItem(title: dayHeader, action: nil, keyEquivalent: "")
                        headerItem.isEnabled = false
                        menu.addItem(headerItem)
                        lastDayHeader = dayHeader
                    }
                    menu.addItem(makeEventMenuItem(for: event, now: now))
                }
            }
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenInCmdBar),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    private func makeEventMenuItem(for event: CalendarEventItem, now: Date) -> NSMenuItem {
        let menuItem = NSMenuItem()
        let hostingView = NSHostingView(
            rootView: CalendarMenuItemRowView(
                event: event,
                now: now,
                onSelect: { [weak self] useSecondary in
                    guard let self else { return }
                    self.menu.cancelTracking()
                    if useSecondary && event.meetingURL != nil {
                        CalendarManager.joinMeeting(event: event)
                    } else {
                        CalendarManager.openInCalendar(event: event)
                    }
                }
            )
        )
        hostingView.frame = NSRect(x: 0, y: 0, width: Self.menuRowWidth, height: Self.menuRowHeight)
        menuItem.view = hostingView
        return menuItem
    }

    @objc private func handleOpenInCmdBar() {
        onOpenCalendar()
    }
}

private struct CalendarMenuItemRowView: View {
    let event: CalendarEventItem
    let now: Date
    let onSelect: (Bool) -> Void

    @State private var isHovered = false

    private var subtitleText: String {
        "\(event.formattedSubtitle(relativeTo: now, includeDay: false)) · \(event.calendarTitle)"
    }

    private var iconColor: Color {
        if let rgb = event.calendarColor {
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        return .secondary
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: event.meetingURL != nil ? "video" : "calendar")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(subtitleText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.10) : .clear)
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            let useSecondary = NSEvent.modifierFlags.contains(.command)
            onSelect(useSecondary)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Reminders Menu Bar Item

final class RemindersMenuBarController: NSObject, NSMenuDelegate {
    private static let menuRowWidth: CGFloat = 320
    private static let menuRowHeight: CGFloat = 44

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var isMenuOpen = false
    private let settings: SettingsStore
    private let remindersManager: RemindersManager
    private let onOpenReminders: () -> Void
    private var currentReminders: [ReminderItem] = []
    private var isLoading = false
    private var fetchTask: Task<Void, Never>?
    private var refreshTimer: Timer?
    private var eventStoreObserver: NSObjectProtocol?

    init(
        settings: SettingsStore,
        remindersManager: RemindersManager,
        onOpenReminders: @escaping () -> Void
    ) {
        self.settings = settings
        self.remindersManager = remindersManager
        self.onOpenReminders = onOpenReminders
        super.init()
        menu.delegate = self
    }

    func update() {
        guard settings.isCommandEnabled(.reminders),
              settings.showRemindersInMenuBar
        else {
            removeStatusItem()
            return
        }

        ensureObservers()
        let item = ensureStatusItem()
        guard let button = item.button else { return }

        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
        let image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Reminders")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
        button.attributedTitle = NSAttributedString(string: "")
        button.toolTip = "Reminders"
        item.length = NSStatusItem.squareLength

        refreshReminders()
    }

    func removeStatusItem() {
        fetchTask?.cancel()
        fetchTask = nil
        refreshTimer?.invalidate()
        refreshTimer = nil
        if let eventStoreObserver {
            NotificationCenter.default.removeObserver(eventStoreObserver)
            self.eventStoreObserver = nil
        }
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = menu
        self.statusItem = item
        return item
    }

    private func ensureObservers() {
        if refreshTimer == nil {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshReminders()
                }
            }
        }
        if eventStoreObserver == nil {
            eventStoreObserver = NotificationCenter.default.addObserver(
                forName: .EKEventStoreChanged,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshReminders()
                }
            }
        }
    }

    private func refreshReminders() {
        fetchTask?.cancel()
        guard remindersManager.accessState == .authorized else {
            currentReminders = []
            statusItem?.button?.toolTip = "Reminders"
            if isMenuOpen { populateMenu() }
            return
        }

        isLoading = true
        let filter = settings.remindersFilter
        fetchTask = Task { [weak self] in
            guard let self else { return }
            let items = await self.remindersManager.fetchReminders(filter: filter)
            guard !Task.isCancelled else { return }
            self.isLoading = false
            self.currentReminders = items
            if items.isEmpty {
                self.statusItem?.button?.toolTip = "Reminders"
            } else {
                let countLabel = items.count == 1 ? "1 reminder" : "\(items.count) reminders"
                self.statusItem?.button?.toolTip = "Reminders — \(countLabel)"
            }
            if self.isMenuOpen {
                self.populateMenu()
            }
        }
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        populateMenu()
        refreshReminders()
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
    }

    private func populateMenu() {
        menu.removeAllItems()
        let now = Date()

        if remindersManager.accessState != .authorized {
            let item = NSMenuItem(
                title: "Reminders access not granted",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else if isLoading && currentReminders.isEmpty {
            let item = NSMenuItem(
                title: "Loading…",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else if currentReminders.isEmpty {
            let item = NSMenuItem(
                title: "No reminders",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else {
            for reminder in currentReminders.prefix(25) {
                menu.addItem(makeReminderMenuItem(for: reminder, now: now))
            }
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenInCmdBar),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    private func makeReminderMenuItem(for reminder: ReminderItem, now: Date) -> NSMenuItem {
        let menuItem = NSMenuItem()
        let hostingView = NSHostingView(
            rootView: ReminderMenuItemRowView(
                item: reminder,
                now: now,
                onSelect: { [weak self] useSecondary in
                    guard let self else { return }
                    self.menu.cancelTracking()
                    if useSecondary {
                        _ = try? self.remindersManager.toggleComplete(identifier: reminder.calendarItemIdentifier)
                        self.refreshReminders()
                    } else {
                        RemindersManager.openInReminders(item: reminder)
                    }
                }
            )
        )
        hostingView.frame = NSRect(x: 0, y: 0, width: Self.menuRowWidth, height: Self.menuRowHeight)
        menuItem.view = hostingView
        return menuItem
    }

    @objc private func handleOpenInCmdBar() {
        onOpenReminders()
    }
}

private struct ReminderMenuItemRowView: View {
    let item: ReminderItem
    let now: Date
    let onSelect: (Bool) -> Void

    @State private var isHovered = false

    private var iconColor: Color {
        if let rgb = item.listColor {
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        return .secondary
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(item.formattedSubtitle(relativeTo: now))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.10) : .clear)
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            let useSecondary = NSEvent.modifierFlags.contains(.command)
            onSelect(useSecondary)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Mail Menu Bar Item

final class MailMenuBarController: NSObject, NSMenuDelegate {
    private static let menuRowWidth: CGFloat = 320
    private static let menuRowHeight: CGFloat = 44

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var isMenuOpen = false
    private let settings: SettingsStore
    private let mailManager: MailManager
    private let onOpenMail: () -> Void
    private var unreadCount: Int = 0
    private var unreadMessages: [MailMessageItem] = []
    private var permissionDenied = false
    private var isLoading = false
    private var fetchTask: Task<Void, Never>?
    private var refreshTimer: Timer?

    init(
        settings: SettingsStore,
        mailManager: MailManager,
        onOpenMail: @escaping () -> Void
    ) {
        self.settings = settings
        self.mailManager = mailManager
        self.onOpenMail = onOpenMail
        super.init()
        menu.delegate = self
    }

    func update() {
        guard settings.isCommandEnabled(.mail),
              settings.showMailInMenuBar
        else {
            removeStatusItem()
            return
        }

        ensureTimer()
        _ = ensureStatusItem()
        updateButtonAppearance()
        refresh()
    }

    func refresh() {
        guard settings.isCommandEnabled(.mail),
              settings.showMailInMenuBar
        else { return }

        fetchTask?.cancel()
        isLoading = true
        let manager = mailManager
        fetchTask = Task { [weak self] in
            let snapshot = await Task.detached(priority: .utility) {
                manager.loadUnreadInboxSnapshot(limit: 25)
            }.value
            guard !Task.isCancelled, let self else { return }
            self.isLoading = false
            self.permissionDenied = snapshot.permissionDenied
            self.unreadCount = snapshot.unreadCount
            self.unreadMessages = snapshot.messages
            self.updateButtonAppearance()
            if self.isMenuOpen {
                self.populateMenu()
            }
        }
    }

    func removeStatusItem() {
        fetchTask?.cancel()
        fetchTask = nil
        refreshTimer?.invalidate()
        refreshTimer = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        self.statusItem = item
        return item
    }

    private func ensureTimer() {
        if refreshTimer == nil {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                }
            }
        }
    }

    private func updateButtonAppearance() {
        guard let item = statusItem, let button = item.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
        let symbolName = unreadCount > 0 ? "envelope.badge" : "envelope"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Mail")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image

        if unreadCount > 0 {
            let countText = unreadCount > 99 ? "99+" : "\(unreadCount)"
            let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.imagePosition = .imageLeading
            button.attributedTitle = NSAttributedString(
                string: " \(countText)",
                attributes: [.font: font]
            )
            let label = unreadCount == 1 ? "1 unread email" : "\(unreadCount) unread emails"
            button.toolTip = "Mail — \(label)"
            item.length = NSStatusItem.variableLength
        } else {
            button.imagePosition = .imageOnly
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "Mail"
            item.length = NSStatusItem.squareLength
        }
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        populateMenu()
        refresh()
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
    }

    private func populateMenu() {
        menu.removeAllItems()
        let now = Date()

        if permissionDenied {
            let item = NSMenuItem(
                title: "Full Disk Access is required",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else if isLoading && unreadMessages.isEmpty {
            let item = NSMenuItem(
                title: "Loading…",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else if unreadMessages.isEmpty {
            let item = NSMenuItem(
                title: "No unread messages",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            menu.addItem(item)
        } else {
            for message in unreadMessages.prefix(25) {
                menu.addItem(makeMailMenuItem(for: message, now: now))
            }
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenInCmdBar),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
    }

    private func makeMailMenuItem(for message: MailMessageItem, now: Date) -> NSMenuItem {
        let menuItem = NSMenuItem()
        let hostingView = NSHostingView(
            rootView: MailMenuItemRowView(
                message: message,
                now: now,
                onSelect: { [weak self] useSecondary in
                    guard let self else { return }
                    self.menu.cancelTracking()
                    if useSecondary {
                        let manager = self.mailManager
                        Task { [weak self] in
                            _ = try? await Task.detached(priority: .userInitiated) {
                                try manager.setReadStatus(messageIDHeader: message.messageIDHeader, isRead: true)
                            }.value
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            self?.refresh()
                        }
                    } else {
                        MailManager.openInMail(message: message)
                    }
                }
            )
        )
        hostingView.frame = NSRect(x: 0, y: 0, width: Self.menuRowWidth, height: Self.menuRowHeight)
        menuItem.view = hostingView
        return menuItem
    }

    @objc private func handleOpenInCmdBar() {
        onOpenMail()
    }
}

private struct MailMenuItemRowView: View {
    let message: MailMessageItem
    let now: Date
    let onSelect: (Bool) -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: message.isFlagged ? "flag.fill" : "envelope.badge")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(message.isFlagged ? .orange : .blue)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(message.subject)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text("\(message.displaySender) · \(message.formattedDate(relativeTo: now))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.10) : .clear)
                .padding(.horizontal, 5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            let useSecondary = NSEvent.modifierFlags.contains(.command)
            onSelect(useSecondary)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Weather Menu Bar Controller

final class WeatherMenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var isMenuOpen = false
    private let settings: SettingsStore
    private let weatherService: WeatherService
    private let mapsManager: MapsManager
    private let onOpenWeather: () -> Void
    private var activeLocation: WeatherSavedLocation?
    private var activeIsCurrentLocation = false
    private var activeForecast: WeatherForecast?
    private var isLoading = false
    private var fetchTask: Task<Void, Never>?
    private var refreshTimer: Timer?

    init(
        settings: SettingsStore,
        weatherService: WeatherService,
        mapsManager: MapsManager,
        onOpenWeather: @escaping () -> Void
    ) {
        self.settings = settings
        self.weatherService = weatherService
        self.mapsManager = mapsManager
        self.onOpenWeather = onOpenWeather
        super.init()
        menu.delegate = self
    }

    func update() {
        guard settings.isCommandEnabled(.weather),
              settings.showWeatherInMenuBar
        else {
            removeStatusItem()
            return
        }

        ensureTimer()
        _ = ensureStatusItem()
        updateButtonAppearance()
        refresh(force: false)
    }

    func refresh(force: Bool = false) {
        guard settings.isCommandEnabled(.weather),
              settings.showWeatherInMenuBar
        else { return }

        fetchTask?.cancel()
        isLoading = true

        // Seed immediately from cached/persisted location + cached forecast if available
        if activeLocation == nil,
           mapsManager.locationAccessState != .denied,
           let cachedSnapshot = mapsManager.cachedLocation {
            let loc = WeatherSavedLocation.currentLocation(from: cachedSnapshot)
            activeLocation = loc
            activeIsCurrentLocation = true
            if let cachedForecast = weatherService.cachedForecast(for: loc) {
                activeForecast = cachedForecast
                updateButtonAppearance()
            }
        }

        fetchTask = Task { [weak self] in
            guard let self else { return }
            let resolved = await self.resolvePrimaryLocation()
            guard !Task.isCancelled else { return }
            self.activeLocation = resolved?.location
            self.activeIsCurrentLocation = resolved?.isCurrent ?? false

            guard let location = resolved?.location else {
                self.isLoading = false
                self.activeForecast = nil
                self.updateButtonAppearance()
                if self.isMenuOpen {
                    self.populateMenu()
                }
                return
            }

            if let cached = self.weatherService.cachedForecast(for: location) {
                self.activeForecast = cached
                self.updateButtonAppearance()
                if self.isMenuOpen {
                    self.populateMenu()
                }
            }

            if let fetched = try? await self.weatherService.fetchForecast(for: location, forceRefresh: force) {
                guard !Task.isCancelled else { return }
                self.activeForecast = fetched
            }
            self.isLoading = false
            self.updateButtonAppearance()
            if self.isMenuOpen {
                self.populateMenu()
            }
        }
    }

    func removeStatusItem() {
        fetchTask?.cancel()
        fetchTask = nil
        refreshTimer?.invalidate()
        refreshTimer = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func resolvePrimaryLocation() async -> (location: WeatherSavedLocation, isCurrent: Bool)? {
        if mapsManager.locationAccessState != .denied,
           let snapshot = await mapsManager.fetchCurrentLocation() {
            return (WeatherSavedLocation.currentLocation(from: snapshot), true)
        }
        if let first = settings.weatherLocations.first {
            return (first, false)
        }
        return nil
    }

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem {
            return statusItem
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        self.statusItem = item
        return item
    }

    private func ensureTimer() {
        if refreshTimer == nil {
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh(force: true)
                }
            }
        }
    }

    private func updateButtonAppearance() {
        guard let item = statusItem, let button = item.button else { return }
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
        let units = settings.weatherUnits

        if let forecast = activeForecast {
            let symbolName = forecast.current.condition.symbolName
            let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Weather")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image

            let tempText = units.formatTemperature(forecast.current.temperatureC, includeUnit: true)
            let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.imagePosition = .imageLeading
            button.attributedTitle = NSAttributedString(
                string: " \(tempText)",
                attributes: [.font: font]
            )
            let locName = activeLocation?.name ?? "Weather"
            button.toolTip = forecast.summaryText(locationName: locName, units: units)
            item.length = NSStatusItem.variableLength
        } else {
            let image = NSImage(systemSymbolName: "cloud.sun", accessibilityDescription: "Weather")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "Weather"
            item.length = NSStatusItem.squareLength
        }
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        populateMenu()
        refresh(force: false)
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
    }

    private static let menuCardWidth: CGFloat = 264

    private func populateMenu() {
        menu.removeAllItems()
        let units = settings.weatherUnits

        if let location = activeLocation, let forecast = activeForecast {
            let cardItem = NSMenuItem()
            let cardView = WeatherMenuCardView(
                location: location,
                isCurrentLocation: activeIsCurrentLocation,
                forecast: forecast,
                units: units
            )
            let hostingView = NSHostingView(rootView: cardView)
            let fittingSize = hostingView.fittingSize
            hostingView.frame = NSRect(
                x: 0,
                y: 0,
                width: Self.menuCardWidth,
                height: max(fittingSize.height, 140)
            )
            cardItem.view = hostingView
            menu.addItem(cardItem)
            menu.addItem(.separator())
        } else {
            let message = isLoading
                ? "Loading weather…"
                : "Enable Location Services or add a city in Weather"
            let emptyItem = NSMenuItem(title: message, action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
            menu.addItem(.separator())
        }

        let openCmdBarItem = NSMenuItem(
            title: "Open in CmdBar…",
            action: #selector(handleOpenInCmdBar),
            keyEquivalent: ""
        )
        openCmdBarItem.target = self
        menu.addItem(openCmdBarItem)
    }

    @objc private func handleOpenInCmdBar() {
        onOpenWeather()
    }
}

private struct WeatherMenuCardView: View {
    let location: WeatherSavedLocation
    let isCurrentLocation: Bool
    let forecast: WeatherForecast
    let units: WeatherUnits

    var body: some View {
        let upcomingHours = Array(forecast.hourly.prefix(5))
        let windDir = WeatherUnits.compassDirection(fromDegrees: forecast.current.windDirectionDegrees)

        VStack(alignment: .leading, spacing: 10) {
            // Header: City + big temperature on left, condition + H/L on right
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(location.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        if isCurrentLocation {
                            Image(systemName: "location.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                    }

                    Text(units.formatTemperature(forecast.current.temperatureC))
                        .font(.system(size: 32, weight: .regular).monospacedDigit())
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Image(systemName: forecast.current.condition.symbolName)
                        .font(.system(size: 16, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.primary)

                    Text(forecast.current.condition.description)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let today = forecast.today {
                        Text("H:\(units.formatTemperature(today.temperatureMaxC)) L:\(units.formatTemperature(today.temperatureMinC))")
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()
                .opacity(0.35)

            // Secondary metrics: Feels Like, Wind, Humidity
            HStack(spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Feels Like: \(units.formatTemperature(forecast.current.apparentTemperatureC))")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Text("\(units.formatWindSpeed(forecast.current.windSpeedKmh)) \(windDir)")
                    Text("·")
                    Text("\(forecast.current.humidityPercent)%")
                }
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            if !upcomingHours.isEmpty {
                Divider()
                    .opacity(0.35)

                HStack(spacing: 0) {
                    ForEach(Array(upcomingHours.enumerated()), id: \.element.id) { index, point in
                        VStack(spacing: 6) {
                            Text(Self.shortHourLabel(for: point, isFirst: index == 0))
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)

                            Image(systemName: point.condition.symbolName)
                                .font(.system(size: 15, weight: .medium))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.primary)
                                .frame(height: 18)

                            Text(units.formatTemperature(point.temperatureC))
                                .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(width: 264, alignment: .leading)
    }

    private static func shortHourLabel(for point: WeatherHourlyPoint, isFirst: Bool) -> String {
        guard let tIndex = point.time.firstIndex(of: "T") else {
            return isFirst ? "Now" : point.time
        }
        let hm = String(point.time[point.time.index(after: tIndex)...])
        return String(hm.prefix(2))
    }
}
