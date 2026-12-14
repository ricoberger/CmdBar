import AVFoundation
import AudioToolbox
import CoreAudio
import CoreMedia
import Foundation
import Observation
import Speech

nonisolated enum DictationActivationMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case toggle
    case holdToTalk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .toggle: return "Toggle"
        case .holdToTalk: return "Hold to Talk"
        }
    }
}

nonisolated struct DictationLanguage: Identifiable, Hashable, Codable, Sendable {
    let identifier: String

    var id: String { identifier }

    var locale: Locale {
        Locale(identifier: identifier)
    }

    var displayName: String {
        let current = Locale.current
        if let localized = current.localizedString(forIdentifier: identifier), !localized.isEmpty {
            return localized.prefix(1).uppercased() + localized.dropFirst()
        }
        return identifier
    }

    var shortCode: String {
        let normalized = identifier.replacingOccurrences(of: "_", with: "-")
        let parts = normalized.split(separator: "-")
        if parts.count >= 2 {
            return "\(parts[0].lowercased())-\(parts[1].uppercased())"
        }
        return normalized.lowercased()
    }

    init(identifier: String) {
        self.identifier = identifier.replacingOccurrences(of: "_", with: "-")
    }

    init(locale: Locale) {
        self.init(identifier: locale.identifier)
    }

    static func isSameLocale(_ lhs: Locale, _ rhs: Locale) -> Bool {
        let lID = lhs.identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        let rID = rhs.identifier.replacingOccurrences(of: "_", with: "-").lowercased()
        if lID == rID { return true }
        return lhs.language.languageCode?.identifier.lowercased() == rhs.language.languageCode?.identifier.lowercased()
            && lhs.region?.identifier.lowercased() == rhs.region?.identifier.lowercased()
    }

    static func isSameLanguage(_ lhs: DictationLanguage, _ rhs: DictationLanguage) -> Bool {
        isSameLocale(lhs.locale, rhs.locale)
    }

    /// Picks the best default locale from supported locales given the user's current system locale.
    static func defaultLocaleIdentifier(
        from supported: [DictationLanguage],
        current: Locale = .current
    ) -> String {
        if let exact = supported.first(where: { isSameLocale($0.locale, current) }) {
            return exact.identifier
        }
        if let currentLang = current.language.languageCode?.identifier.lowercased() {
            if currentLang == "en",
               let enUS = supported.first(where: { $0.identifier.lowercased() == "en-us" })
            {
                return enUS.identifier
            }
            if let sameLang = supported.first(where: {
                $0.locale.language.languageCode?.identifier.lowercased() == currentLang
            }) {
                return sameLang.identifier
            }
        }
        if let enUS = supported.first(where: { $0.identifier.lowercased() == "en-us" }) {
            return enUS.identifier
        }
        return supported.first?.identifier ?? "en-US"
    }

    static let fallbackList: [DictationLanguage] = [
        "en-US", "en-GB", "de-DE", "fr-FR", "es-ES", "it-IT",
        "ja-JP", "ko-KR", "pt-BR", "zh-CN", "zh-TW"
    ]
    .map { DictationLanguage(identifier: $0) }
    .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
}

nonisolated enum DictationModelStatus: Equatable, Sendable {
    case installed
    case notInstalled
    case downloading(Double)
    case unsupported
}

nonisolated struct DictationLanguageInfo: Identifiable, Equatable, Sendable {
    let language: DictationLanguage
    let status: DictationModelStatus

    var id: String { language.id }
}

nonisolated enum DictationState: Equatable, Sendable {
    case idle
    case preparing
    case downloadingModel(language: DictationLanguage, progress: Double)
    case recording
    case finalizing
    case error(String)

    var isActiveSession: Bool {
        switch self {
        case .preparing, .downloadingModel, .recording, .finalizing:
            return true
        case .idle, .error:
            return false
        }
    }
}

nonisolated enum DictationPermissionStatus: Equatable, Sendable {
    case authorized
    case notDetermined
    case denied
}

/// Pure helper for audio buffer format conversion and RMS level computation on the audio thread.
nonisolated final class DictationAudioProcessor: @unchecked Sendable {
    private var converter: AVAudioConverter?
    private var lastSourceFormat: AVAudioFormat?
    private let targetFormat: AVAudioFormat
    private let continuation: AsyncStream<AnalyzerInput>.Continuation
    private let onLevel: @Sendable (Float) -> Void
    private var lastLevelReportTime: CFAbsoluteTime = 0

    init(
        targetFormat: AVAudioFormat,
        continuation: AsyncStream<AnalyzerInput>.Continuation,
        onLevel: @escaping @Sendable (Float) -> Void
    ) {
        self.targetFormat = targetFormat
        self.continuation = continuation
        self.onLevel = onLevel
    }

    func process(_ buffer: AVAudioPCMBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastLevelReportTime >= 0.05 {
            lastLevelReportTime = now
            onLevel(Self.normalizedLevel(from: buffer))
        }

        if let outputBuffer = convert(buffer) {
            continuation.yield(AnalyzerInput(buffer: outputBuffer))
        }
    }

    private func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let sourceFormat = buffer.format
        if sourceFormat == targetFormat {
            return buffer
        }

        if lastSourceFormat != sourceFormat || converter == nil {
            lastSourceFormat = sourceFormat
            converter = AVAudioConverter(from: sourceFormat, to: targetFormat)
        }
        guard let converter else {
            return nil
        }

        let ratio = targetFormat.sampleRate / sourceFormat.sampleRate
        let outputCapacity = max(1, AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)) + 16)
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputCapacity) else {
            return nil
        }

        var error: NSError?
        var consumed = false
        let status = converter.convert(to: converted, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard error == nil, status != .error, converted.frameLength > 0 else {
            return nil
        }
        return converted
    }

    /// Computes a normalized 0...1 visual audio level from a PCM buffer using dB scaling.
    static func normalizedLevel(from buffer: AVAudioPCMBuffer) -> Float {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }

        var sumSquares: Float = 0
        if let channelData = buffer.floatChannelData {
            let samples = channelData[0]
            for i in 0..<frameCount {
                let s = samples[i]
                sumSquares += s * s
            }
        } else if let channelData = buffer.int16ChannelData {
            let samples = channelData[0]
            let scale: Float = 1.0 / Float(Int16.max)
            for i in 0..<frameCount {
                let s = Float(samples[i]) * scale
                sumSquares += s * s
            }
        } else {
            return 0
        }

        let rms = sqrt(sumSquares / Float(frameCount))
        guard rms > 0.0001 else { return 0 }
        let db = 20 * log10(rms)
        // Map -55 dB ... -8 dB into 0 ... 1
        let normalized = (db + 55.0) / 47.0
        return min(1.0, max(0.0, normalized))
    }

    /// Joins finalized and volatile transcript segments with clean spacing.
    static func joinTranscript(finalized: String, volatile: String) -> String {
        let f = finalized.trimmingCharacters(in: .whitespacesAndNewlines)
        let v = volatile.trimmingCharacters(in: .whitespacesAndNewlines)
        if f.isEmpty { return v }
        if v.isEmpty { return f }
        if finalized.hasSuffix(" ") || volatile.hasPrefix(" ") {
            return (f + " " + v).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "\(f) \(v)"
    }
}

/// Temporarily mutes the default CoreAudio output device during dictation and restores its previous state on stop/cancel.
private final class DictationOutputMuter {
    private struct SavedMute {
        let deviceID: AudioDeviceID
        let element: AudioObjectPropertyElement
    }

    private var savedMute: SavedMute?
    private var pendingRestoreTask: Task<Void, Never>?

    var isMutedByUs: Bool { savedMute != nil }

    func muteIfNeeded() {
        pendingRestoreTask?.cancel()
        pendingRestoreTask = nil
        guard savedMute == nil else { return }
        guard let deviceID = defaultOutputDeviceID() else { return }

        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
        ]
        for element in candidateElements {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var settable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, !settable.boolValue {
                continue
            }
            var muted: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted) == noErr else {
                continue
            }
            // Already muted by the user — leave untouched and don't unmute on stop.
            if muted != 0 { return }

            var muteValue: UInt32 = 1
            if AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &muteValue) == noErr {
                savedMute = SavedMute(deviceID: deviceID, element: element)
                return
            }
        }
    }

    func restoreIfNeeded(delay: Duration = .zero) {
        pendingRestoreTask?.cancel()
        pendingRestoreTask = nil
        guard savedMute != nil else { return }

        if delay == .zero {
            performRestore()
            return
        }

        pendingRestoreTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.performRestore()
        }
    }

    private func performRestore() {
        pendingRestoreTask = nil
        guard let saved = savedMute else { return }
        savedMute = nil

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: saved.element
        )
        var unmuteValue: UInt32 = 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectSetPropertyData(saved.deviceID, &address, 0, nil, size, &unmuteValue)
    }

    private func defaultOutputDeviceID() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        ) == noErr, deviceID != kAudioObjectUnknown else {
            return nil
        }
        return deviceID
    }
}

/// Bridges `AVCaptureAudioDataOutput` sample buffers into `DictationAudioProcessor` on a serial capture queue.
private nonisolated final class DictationCaptureDelegate: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let processor: DictationAudioProcessor

    init(processor: DictationAudioProcessor) {
        self.processor = processor
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer) else { return }
        let frameCount = CMSampleBufferGetNumSamples(sampleBuffer)
        guard frameCount > 0 else { return }

        let pcmFormat = AVAudioFormat(cmAudioFormatDescription: formatDesc)
        guard let pcmBuffer = AVAudioPCMBuffer(
            pcmFormat: pcmFormat,
            frameCapacity: AVAudioFrameCount(frameCount)
        ) else {
            return
        }
        pcmBuffer.frameLength = AVAudioFrameCount(frameCount)

        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sampleBuffer,
            at: 0,
            frameCount: Int32(frameCount),
            into: pcmBuffer.mutableAudioBufferList
        )
        guard status == noErr else { return }

        processor.process(pcmBuffer)
    }
}

@Observable
final class DictationManager {
    static let maxRecordingDuration: Int = 300 // 5 minutes
    static let waveformBarCount: Int = 72

    private(set) var state: DictationState = .idle
    private(set) var finalizedTranscript: String = ""
    private(set) var volatileTranscript: String = ""
    private(set) var audioLevels: [Float] = Array(repeating: 0, count: waveformBarCount)
    private(set) var elapsedSeconds: Int = 0

    private(set) var supportedLanguages: [DictationLanguage] = DictationLanguage.fallbackList
    private(set) var languageInfos: [DictationLanguageInfo] = []
    private(set) var isRefreshingLanguages: Bool = false
    private(set) var activeDownloadProgress: [String: Double] = [:]

    var onMaxDurationReached: (() -> Void)?

    var combinedTranscript: String {
        DictationAudioProcessor.joinTranscript(finalized: finalizedTranscript, volatile: volatileTranscript)
    }

    private var sessionToken: UUID = UUID()
    private var captureSession: AVCaptureSession?
    private var captureDelegate: DictationCaptureDelegate?
    private let captureQueue = DispatchQueue(label: "de.ricoberger.CmdBar.dictation.capture", qos: .userInitiated)
    private let outputMuter = DictationOutputMuter()
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var pendingCleanupTask: Task<Void, Never>?
    private var elapsedTimer: Timer?

    // MARK: - Permissions

    nonisolated static func microphonePermissionStatus() -> DictationPermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        case .denied, .restricted: return .denied
        @unknown default: return .denied
        }
    }

    nonisolated static func speechRecognitionPermissionStatus() -> DictationPermissionStatus {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        case .denied, .restricted: return .denied
        @unknown default: return .denied
        }
    }

    static func requestMicrophonePermission() async -> Bool {
        switch microphonePermissionStatus() {
        case .authorized:
            return true
        case .denied:
            return false
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        }
    }

    static func requestSpeechRecognitionPermission() async -> Bool {
        switch speechRecognitionPermissionStatus() {
        case .authorized:
            return true
        case .denied:
            return false
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
        }
    }

    // MARK: - Languages & On-Device Models

    func refreshLanguages() async {
        isRefreshingLanguages = true
        defer { isRefreshingLanguages = false }

        let supported = await SpeechTranscriber.supportedLocales
        let installed = await SpeechTranscriber.installedLocales

        var seen: Set<String> = []
        var languages: [DictationLanguage] = []
        for locale in supported {
            let lang = DictationLanguage(locale: locale)
            if seen.insert(lang.identifier.lowercased()).inserted {
                languages.append(lang)
            }
        }
        languages.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }

        if !languages.isEmpty {
            supportedLanguages = languages
        }

        let infos: [DictationLanguageInfo] = supportedLanguages.map { lang in
            if let progress = activeDownloadProgress[lang.identifier] {
                return DictationLanguageInfo(language: lang, status: .downloading(progress))
            }
            let isInstalled = installed.contains { DictationLanguage.isSameLocale($0, lang.locale) }
            return DictationLanguageInfo(language: lang, status: isInstalled ? .installed : .notInstalled)
        }
        languageInfos = infos
    }

    func isInstalled(_ language: DictationLanguage) -> Bool {
        languageInfos.first(where: { DictationLanguage.isSameLanguage($0.language, language) })?.status == .installed
    }

    func downloadModel(for language: DictationLanguage) async throws {
        guard let resolvedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: language.locale) else {
            throw NSError(
                domain: "CmdBar.Dictation",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "\(language.displayName) is not supported for on-device dictation."]
            )
        }

        let transcriber = SpeechTranscriber(locale: resolvedLocale, preset: .progressiveTranscription)
        guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else {
            await refreshLanguages()
            return
        }

        activeDownloadProgress[language.identifier] = 0
        updateLanguageStatus(language, status: .downloading(0))

        let progress = request.progress
        let progressTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let fraction = min(1.0, max(0.0, progress.fractionCompleted))
                self?.activeDownloadProgress[language.identifier] = fraction
                self?.updateLanguageStatus(language, status: .downloading(fraction))
                try? await Task.sleep(for: .milliseconds(150))
            }
        }

        defer {
            progressTask.cancel()
            activeDownloadProgress.removeValue(forKey: language.identifier)
        }

        try await request.downloadAndInstall()
        await refreshLanguages()
    }

    private func updateLanguageStatus(_ language: DictationLanguage, status: DictationModelStatus) {
        if let idx = languageInfos.firstIndex(where: { DictationLanguage.isSameLanguage($0.language, language) }) {
            languageInfos[idx] = DictationLanguageInfo(language: languageInfos[idx].language, status: status)
        }
    }

    // MARK: - Recording & Transcription Lifecycle

    func start(localeIdentifier: String, microphoneUID: String?, muteOutput: Bool = true) async {
        cancel(preserveAudioMute: muteOutput)

        let token = UUID()
        sessionToken = token
        state = .preparing
        finalizedTranscript = ""
        volatileTranscript = ""
        audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
        elapsedSeconds = 0

        if !muteOutput {
            outputMuter.restoreIfNeeded()
        }

        // Wait for any previous SpeechAnalyzer teardown to finish before starting a new session.
        if let cleanup = pendingCleanupTask {
            await cleanup.value
        }
        guard sessionToken == token else { return }

        guard SpeechTranscriber.isAvailable else {
            state = .error("On-device speech transcription is not available on this Mac.")
            return
        }

        let micGranted = await Self.requestMicrophonePermission()
        guard sessionToken == token else { return }
        guard micGranted else {
            state = .error("Microphone permission is required. Enable it in System Settings → Privacy & Security → Microphone.")
            return
        }

        let speechGranted = await Self.requestSpeechRecognitionPermission()
        guard sessionToken == token else { return }
        guard speechGranted else {
            state = .error("Speech Recognition permission is required. Enable it in System Settings → Privacy & Security → Speech Recognition.")
            return
        }

        let requestedLanguage = DictationLanguage(identifier: localeIdentifier)
        guard let resolvedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: requestedLanguage.locale) else {
            guard sessionToken == token else { return }
            state = .error("\(requestedLanguage.displayName) is not supported for on-device dictation.")
            return
        }
        guard sessionToken == token else { return }

        let transcriber = SpeechTranscriber(
            locale: resolvedLocale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults, .fastResults],
            attributeOptions: []
        )

        // Ensure on-device speech assets are installed (auto-download if needed)
        let assetStatus = await AssetInventory.status(forModules: [transcriber])
        guard sessionToken == token else { return }

        switch assetStatus {
        case .unsupported:
            state = .error("\(requestedLanguage.displayName) on-device speech model is unsupported on this Mac.")
            return
        case .supported, .downloading:
            do {
                if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                    guard sessionToken == token else { return }
                    state = .downloadingModel(language: requestedLanguage, progress: 0)
                    let progress = request.progress
                    let progressTask = Task { @MainActor [weak self] in
                        while !Task.isCancelled {
                            guard let self, self.sessionToken == token else { break }
                            let fraction = min(1.0, max(0.0, progress.fractionCompleted))
                            self.state = .downloadingModel(language: requestedLanguage, progress: fraction)
                            self.activeDownloadProgress[requestedLanguage.identifier] = fraction
                            self.updateLanguageStatus(requestedLanguage, status: .downloading(fraction))
                            try? await Task.sleep(for: .milliseconds(150))
                        }
                    }
                    defer {
                        progressTask.cancel()
                        activeDownloadProgress.removeValue(forKey: requestedLanguage.identifier)
                    }
                    try await request.downloadAndInstall()
                    guard sessionToken == token else { return }
                    await refreshLanguages()
                }
            } catch {
                guard sessionToken == token else { return }
                state = .error("Failed to download speech model: \(error.localizedDescription)")
                return
            }
        case .installed:
            break
        @unknown default:
            break
        }

        guard sessionToken == token else { return }
        state = .preparing

        // Resolve microphone via AVCaptureDevice (input-only capture avoids macOS AVAudioEngine
        // AUHAL duplex format mismatches when Bluetooth headsets switch A2DP <-> HFP).
        let device: AVCaptureDevice?
        if let uid = microphoneUID, !uid.isEmpty {
            device = AVCaptureDevice(uniqueID: uid) ?? AVCaptureDevice.default(for: .audio)
        } else {
            device = AVCaptureDevice.default(for: .audio)
        }
        guard let device else {
            state = .error("No active microphone input was found.")
            return
        }

        guard let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(
            compatibleWith: [transcriber]
        ) else {
            guard sessionToken == token else { return }
            state = .error("Could not negotiate a compatible audio format.")
            return
        }
        guard sessionToken == token else { return }

        let options = SpeechAnalyzer.Options(priority: .userInitiated, modelRetention: .lingering)
        let speechAnalyzer = SpeechAnalyzer(modules: [transcriber], options: options)

        do {
            try await speechAnalyzer.prepareToAnalyze(in: analyzerFormat)
        } catch {
            guard sessionToken == token else { return }
            state = .error("Failed to prepare speech analyzer: \(error.localizedDescription)")
            return
        }
        guard sessionToken == token else { return }

        let (inputStream, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let processor = DictationAudioProcessor(
            targetFormat: analyzerFormat,
            continuation: continuation
        ) { [weak self] level in
            Task { @MainActor [weak self] in
                guard let self, self.sessionToken == token, self.state == .recording else { return }
                self.appendAudioLevel(level)
            }
        }
        let delegate = DictationCaptureDelegate(processor: processor)

        let session = AVCaptureSession()
        do {
            let input = try AVCaptureDeviceInput(device: device)
            let output = AVCaptureAudioDataOutput()
            output.audioSettings = analyzerFormat.settings
            output.setSampleBufferDelegate(delegate, queue: captureQueue)

            session.beginConfiguration()
            guard session.canAddInput(input), session.canAddOutput(output) else {
                session.commitConfiguration()
                state = .error("Could not configure microphone capture.")
                return
            }
            session.addInput(input)
            session.addOutput(output)
            session.commitConfiguration()
        } catch {
            guard sessionToken == token else { return }
            state = .error("Could not access microphone: \(error.localizedDescription)")
            return
        }

        self.captureSession = session
        self.captureDelegate = delegate
        self.analyzer = speechAnalyzer
        self.inputContinuation = continuation

        self.resultsTask = Task { @MainActor [weak self] in
            do {
                for try await result in transcriber.results {
                    guard let self, self.sessionToken == token else { break }
                    let piece = String(result.text.characters)
                    if result.isFinal {
                        self.finalizedTranscript = DictationAudioProcessor.joinTranscript(
                            finalized: self.finalizedTranscript,
                            volatile: piece
                        )
                        self.volatileTranscript = ""
                    } else {
                        self.volatileTranscript = piece
                    }
                }
            } catch {
                guard let self, self.sessionToken == token else { return }
                if self.state == .recording {
                    self.state = .error(error.localizedDescription)
                }
            }
        }

        do {
            try await speechAnalyzer.start(inputSequence: inputStream)
        } catch {
            guard sessionToken == token else { return }
            cleanupCaptureAndTimer()
            inputContinuation?.finish()
            inputContinuation = nil
            let failedAnalyzer = analyzer
            analyzer = nil
            if let failedAnalyzer {
                await failedAnalyzer.cancelAndFinishNow()
            }
            state = .error("Could not start recording: \(error.localizedDescription)")
            return
        }

        guard sessionToken == token else {
            cancel()
            return
        }

        if muteOutput {
            outputMuter.muteIfNeeded()
        }

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            captureQueue.async {
                session.startRunning()
                cont.resume()
            }
        }

        guard sessionToken == token else {
            cancel()
            return
        }

        state = .recording
        startElapsedTimer(token: token)
    }

    /// Stops audio capture, flushes the analyzer to finalize pending words, and returns the transcript.
    func stopAndFinalize() async -> String {
        guard state == .recording || state == .preparing else {
            let text = combinedTranscript
            cancel()
            return text
        }

        let token = sessionToken
        state = .finalizing
        let stoppedSession = detachCaptureAndTimer()
        if let stoppedSession {
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                captureQueue.async {
                    stoppedSession.stopRunning()
                    cont.resume()
                }
            }
        }
        // Delay unmuting so Bluetooth headsets finish switching back from HFP to A2DP before audio resumes.
        outputMuter.restoreIfNeeded(delay: .seconds(2))
        inputContinuation?.finish()
        inputContinuation = nil

        if let speechAnalyzer = analyzer {
            try? await speechAnalyzer.finalizeAndFinishThroughEndOfInput()
        }

        if let task = resultsTask {
            await task.value
        }

        let result = combinedTranscript
        if sessionToken == token {
            analyzer = nil
            resultsTask = nil
            state = .idle
            audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
        }
        return result
    }

    /// Immediately cancels recording/downloading without waiting for finalization.
    func cancel(preserveAudioMute: Bool = false, restoreAudioImmediately: Bool = false) {
        sessionToken = UUID()
        let oldSession = detachCaptureAndTimer()
        if !preserveAudioMute {
            outputMuter.restoreIfNeeded(delay: restoreAudioImmediately ? .zero : .seconds(2))
        }
        inputContinuation?.finish()
        inputContinuation = nil

        let oldResultsTask = resultsTask
        resultsTask = nil
        oldResultsTask?.cancel()

        let oldAnalyzer = analyzer
        analyzer = nil
        if oldSession != nil || oldAnalyzer != nil || oldResultsTask != nil {
            let previousCleanup = pendingCleanupTask
            let queue = captureQueue
            pendingCleanupTask = Task {
                await previousCleanup?.value
                if let oldSession {
                    await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                        queue.async {
                            oldSession.stopRunning()
                            cont.resume()
                        }
                    }
                }
                if let oldAnalyzer {
                    await oldAnalyzer.cancelAndFinishNow()
                }
                _ = await oldResultsTask?.value
            }
        }

        state = .idle
        finalizedTranscript = ""
        volatileTranscript = ""
        audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
        elapsedSeconds = 0
    }

    // MARK: - Helpers

    private func appendAudioLevel(_ level: Float) {
        if audioLevels.count >= Self.waveformBarCount {
            audioLevels.removeFirst()
        }
        audioLevels.append(level)
    }

    private func startElapsedTimer(token: UUID) {
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.sessionToken == token, self.state == .recording else { return }
                self.elapsedSeconds += 1
                if self.elapsedSeconds >= Self.maxRecordingDuration {
                    self.onMaxDurationReached?()
                }
            }
        }
    }

    private func detachCaptureAndTimer() -> AVCaptureSession? {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        let session = captureSession
        captureSession = nil
        captureDelegate = nil
        return session
    }

    private func cleanupCaptureAndTimer() {
        if let session = detachCaptureAndTimer() {
            captureQueue.async {
                session.stopRunning()
            }
        }
    }
}
