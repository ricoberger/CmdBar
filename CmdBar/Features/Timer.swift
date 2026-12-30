import AppKit
import Foundation
import Observation
import UserNotifications

nonisolated struct TimerDraft: Equatable, Sendable {
    let duration: TimeInterval
    let label: String?

    var formattedDuration: String {
        Self.formatDuration(duration)
    }

    var displayTitle: String {
        if let label, !label.isEmpty {
            return "Start Timer: \(formattedDuration) — \(label)"
        }
        return "Start Timer: \(formattedDuration)"
    }

    /// Parses duration inputs such as:
    /// - `"5m"`, `"90s"`, `"1h 30m"`, `"1h30m15s"`
    /// - `"5m Tea"`, `"1h 30m Standup"`, `"10 Break"`
    /// - `"1:30"` (`mm:ss`), `"1:05:30"` (`hh:mm:ss`)
    /// - Plain positive number `"10"` (interpreted as minutes)
    static func parse(_ raw: String) -> TimerDraft? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return nil }

        var totalSeconds: TimeInterval = 0
        var consumedTokens = 0

        for (index, token) in tokens.enumerated() {
            if let seconds = parseClockToken(token) {
                totalSeconds += seconds
                consumedTokens = index + 1
            } else if let seconds = parseUnitDurationToken(token) {
                totalSeconds += seconds
                consumedTokens = index + 1
            } else if index == 0, let plainMinutes = Double(token), plainMinutes > 0 {
                totalSeconds += plainMinutes * 60
                consumedTokens = 1
            } else {
                break
            }
        }

        let roundedSeconds = floor(totalSeconds)
        guard consumedTokens > 0, roundedSeconds >= 1, roundedSeconds <= 24 * 60 * 60 else {
            return nil
        }

        let remainingTokens = tokens.dropFirst(consumedTokens)
        let labelText = remainingTokens.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return TimerDraft(
            duration: roundedSeconds,
            label: labelText.isEmpty ? nil : labelText
        )
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    private static func parseClockToken(_ token: String) -> TimeInterval? {
        let parts = token.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3 else { return nil }
        let nums = parts.compactMap { Int($0) }
        guard nums.count == parts.count, nums.allSatisfy({ $0 >= 0 }) else { return nil }
        if nums.count == 2 {
            let seconds = nums[0] * 60 + nums[1]
            return seconds > 0 ? TimeInterval(seconds) : nil
        } else {
            let seconds = nums[0] * 3600 + nums[1] * 60 + nums[2]
            return seconds > 0 ? TimeInterval(seconds) : nil
        }
    }

    private static func parseUnitDurationToken(_ token: String) -> TimeInterval? {
        let lower = token.lowercased()
        let chars = Array(lower)
        var i = 0
        var total: TimeInterval = 0
        var matchedAny = false

        while i < chars.count {
            let numStart = i
            while i < chars.count && (chars[i].isNumber || chars[i] == ".") {
                i += 1
            }
            guard i > numStart, let value = Double(String(chars[numStart..<i])), value > 0 else {
                return nil
            }

            let unitStart = i
            while i < chars.count && chars[i].isLetter {
                i += 1
            }
            guard i > unitStart else { return nil }
            let unit = String(chars[unitStart..<i])

            switch unit {
            case "h", "hr", "hrs", "hour", "hours":
                total += value * 3600
            case "m", "min", "mins", "minute", "minutes":
                total += value * 60
            case "s", "sec", "secs", "second", "seconds":
                total += value
            default:
                return nil
            }
            matchedAny = true
        }

        return matchedAny && total > 0 ? total : nil
    }
}

nonisolated struct TimerItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let label: String?
    let totalDuration: TimeInterval
    var remainingSeconds: TimeInterval
    var endDate: Date?
    var isPaused: Bool

    var displayTitle: String {
        if let label, !label.isEmpty {
            return "\(formattedRemaining) — \(label)"
        }
        return formattedRemaining
    }

    var displaySubtitle: String {
        let state = isPaused ? "Paused" : "Running"
        return "\(state) · Total \(TimerDraft.formatDuration(totalDuration))"
    }

    var formattedRemaining: String {
        TimerDraft.formatDuration(remainingSeconds)
    }
}

@Observable
final class TimerManager {
    private(set) var timers: [TimerItem] = []

    var onTick: (() -> Void)?
    var onFinished: ((TimerItem) -> Void)?

    private var tickTimer: Timer?
    private let enableNotifications: Bool

    init(enableNotifications: Bool = true) {
        self.enableNotifications = enableNotifications
    }

    var shortestActiveTimer: TimerItem? {
        timers
            .filter { !$0.isPaused }
            .min { $0.remainingSeconds < $1.remainingSeconds }
    }

    /// Prefers the shortest running timer, falling back to the shortest paused timer
    /// so paused timers remain visible in the menu bar.
    var menuBarTimer: TimerItem? {
        shortestActiveTimer ?? timers.min { $0.remainingSeconds < $1.remainingSeconds }
    }

    @discardableResult
    func startTimer(duration: TimeInterval, label: String?) -> TimerItem {
        let clamped = max(1, floor(duration))
        let now = Date()
        let item = TimerItem(
            id: UUID(),
            label: label,
            totalDuration: clamped,
            remainingSeconds: clamped,
            endDate: now.addingTimeInterval(clamped),
            isPaused: false
        )
        timers.append(item)
        sortTimers()
        ensureTickerRunning()
        if enableNotifications {
            requestNotificationAuthorizationIfNeeded()
        }
        onTick?()
        return item
    }

    func togglePause(id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        let now = Date()
        if timers[idx].isPaused {
            timers[idx].isPaused = false
            timers[idx].endDate = now.addingTimeInterval(timers[idx].remainingSeconds)
            ensureTickerRunning()
        } else {
            if let endDate = timers[idx].endDate {
                timers[idx].remainingSeconds = max(1, endDate.timeIntervalSince(now))
            }
            timers[idx].isPaused = true
            timers[idx].endDate = nil
            stopTickerIfIdle()
        }
        sortTimers()
        onTick?()
    }

    func cancelTimer(id: UUID) {
        timers.removeAll { $0.id == id }
        stopTickerIfIdle()
        onTick?()
    }

    func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    // MARK: - Private

    private func ensureTickerRunning() {
        guard tickTimer == nil else { return }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickerIfIdle() {
        if timers.allSatisfy(\.isPaused) {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    private func tick() {
        let now = Date()
        var finished: [TimerItem] = []

        for idx in timers.indices {
            guard !timers[idx].isPaused, let endDate = timers[idx].endDate else { continue }
            let remaining = endDate.timeIntervalSince(now)
            if remaining <= 0 {
                var completed = timers[idx]
                completed.remainingSeconds = 0
                finished.append(completed)
            } else {
                timers[idx].remainingSeconds = remaining
            }
        }

        if !finished.isEmpty {
            let finishedIDs = Set(finished.map(\.id))
            timers.removeAll { finishedIDs.contains($0.id) }
            stopTickerIfIdle()
            for item in finished {
                if enableNotifications {
                    deliverFinishedNotification(for: item)
                }
                onFinished?(item)
            }
        }

        sortTimers()
        onTick?()
    }

    private func sortTimers() {
        timers.sort { lhs, rhs in
            if lhs.isPaused != rhs.isPaused { return !lhs.isPaused }
            return lhs.remainingSeconds < rhs.remainingSeconds
        }
    }

    private func requestNotificationAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    private func deliverFinishedNotification(for item: TimerItem) {
        NSSound(named: NSSound.Name("Glass"))?.play()

        let content = UNMutableNotificationContent()
        content.title = item.label.map { "Timer Finished: \($0)" } ?? "Timer Finished"
        content.body = "\(TimerDraft.formatDuration(item.totalDuration)) countdown complete."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "cmdbar-timer-\(item.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
