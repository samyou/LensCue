import AVFoundation
import NaturalLanguage
import Speech

/// Maps cumulative speech hypotheses to wrapped script lines. A recognizer can
/// revise the same words many times. Replay only the changed suffix from its
/// saved script position and never move the displayed line backwards.
struct VoiceMatcher {
    private struct Word {
        let value: String
        let line: Int
        let fraction: Double
    }

    private let lineCount: Int
    private var script: [Word] = []
    private var previous: [String] = []
    private var checkpoints: [Int] = [0]
    private var furthest = 0
    private let startLine: Int

    init(lines: [String], from: Int) {
        lineCount = lines.count
        startLine = min(max(from, 0), lineCount)
        for index in startLine..<lineCount {
            let tokens = Self.tokens(lines[index])
            for (offset, token) in tokens.enumerated() {
                script.append(Word(value: token, line: index,
                                   fraction: Double(offset) / Double(tokens.count)))
            }
        }
    }

    var ended: Bool { furthest == script.count }
    var hasWords: Bool { !script.isEmpty }
    var position: Double {
        guard furthest < script.count else { return Double(lineCount) }
        guard furthest > 0 else { return Double(startLine) }
        // Keep the line fully readable until the speaker finishes its last word.
        let next = script[furthest]
        return Double(next.line) + next.fraction * 0.16
    }

    mutating func resetUtterance() {
        previous = []
        checkpoints = [furthest]
    }

    mutating func receive(_ transcript: String) -> Double? {
        let words = Self.tokens(transcript)
        guard !words.isEmpty, words != previous else { return nil }
        let common = zip(previous, words).prefix { $0 == $1 }.count
        if common == 0 && previous.count >= 4 && words.count <= 2 {
            // Some recognizers start a fresh hypothesis after a long silence.
            resetUtterance()
        }
        checkpoints.removeSubrange((common + 1)...)
        var cursor = checkpoints[common]
        let old = furthest
        for i in common..<words.count {
            if cursor < script.count {
                cursor = match(words, at: i, from: cursor)
            }
            checkpoints.append(cursor)
        }
        previous = words
        furthest = max(furthest, cursor)
        return furthest > old ? position : nil
    }

    private func match(_ words: [String], at i: Int, from cursor: Int) -> Int {
        // Prefer the nearest occurrence. A single common word cannot skip
        // several lines, but a short phrase can recover after an ad lib.
        let token = words[i]
        for end in cursor..<min(cursor + 32, script.count) where script[end].value == token {
            let gap = end - cursor
            if gap == 0 { return end + 1 }
            if i > 0 && words[i - 1] == token { continue }
            if gap <= 2 && token.count >= 3 { return end + 1 }
            let needed = gap < 10 ? 2 : 3
            guard i + 1 >= needed, end + 1 >= needed,
                  checkpoints[i + 1 - needed] == cursor else { continue }
            if (1..<needed).allSatisfy({ words[i - $0] == script[end - $0].value }) {
                return end + 1
            }
        }
        return cursor
    }

    private static func tokens(_ string: String) -> [String] {
        let text = string.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
        var words: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .byWords) {
            value, _, _, _ in
            if let value { words.append(value) }
        }
        return words
    }
}

/// All mutable state and callbacks are confined to the main thread. Only the
/// immutable request for a given tap is captured by the audio render callback.
@MainActor
final class VoiceFollower {
    private var session = UUID()
    private var utterance = UUID()
    private var recognizer: SFSpeechRecognizer?
    private var engine: AVAudioEngine?
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var configurationObserver: NSObjectProtocol?
    private var matcher = VoiceMatcher(lines: [], from: 0)
    private var ready: (() -> Void)?
    private var moved: ((Double) -> Void)?
    private var failed: ((String) -> Void)?

    func start(lines: [String], from: Int, onReady: @escaping () -> Void,
               onPosition: @escaping (Double) -> Void, onError: @escaping (String) -> Void) {
        stop()
        ready = onReady
        moved = onPosition
        failed = onError
        matcher = VoiceMatcher(lines: lines, from: from)
        guard matcher.hasWords else { return fail("No words left to follow. Try restarting.") }
        let id = session
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.session == id else { return }
                guard status == .authorized else {
                    return self.fail("Enable Speech Recognition in System Settings → Privacy & Security.")
                }
                let sample = lines.prefix(30).joined(separator: " ")
                guard let local = self.localRecognizer(for: sample) else {
                    return self.fail("On-device speech is unavailable for this language. Try timed scrolling.")
                }
                self.recognizer = local
                AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.session == id else { return }
                        guard granted else {
                            return self.fail("Enable Microphone in System Settings → Privacy & Security.")
                        }
                        self.listen()
                    }
                }
            }
        }
    }

    private func localRecognizer(for sample: String) -> SFSpeechRecognizer? {
        let current = Locale.current
        let detector = NLLanguageRecognizer()
        detector.processString(sample)
        let guess = detector.languageHypotheses(withMaximum: 1).first
        let language = (sample.count >= 20 && (guess?.value ?? 0) >= 0.75)
            ? guess?.key.rawValue : nil
        let desired = Locale(identifier: language ?? current.identifier)
        let code = desired.language.languageCode
        let region = current.region
        let defaultRegion = desired.language.maximalIdentifier
        let fallback = Locale(identifier: defaultRegion).region
        func rank(_ locale: Locale) -> Int {
            if locale.region == region { return 0 }
            if locale.region == fallback { return 1 }
            return 2
        }
        let options = SFSpeechRecognizer.supportedLocales().filter {
            $0.language.languageCode == code
        }.sorted { left, right in
            let a = rank(left)
            let b = rank(right)
            return a == b ? left.identifier < right.identifier : a < b
        }
        for locale in options {
            if let local = SFSpeechRecognizer(locale: locale), local.supportsOnDeviceRecognition,
               local.isAvailable { return local }
        }
        return nil
    }

    private func listen() {
        guard let recognizer, recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
            return fail("On-device speech is unavailable. Try timed scrolling.")
        }
        let audio = AVAudioEngine()
        let input = audio.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              input.inputFormat(forBus: 0).channelCount > 0 else {
            return fail("No microphone found. Check your sound input.")
        }
        let buffer = SFSpeechAudioBufferRecognitionRequest()
        buffer.requiresOnDeviceRecognition = true
        buffer.shouldReportPartialResults = true
        buffer.taskHint = .dictation
        engine = audio
        request = buffer
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { pcm, _ in
            buffer.append(pcm)
        }
        matcher.resetUtterance()
        let token = utterance
        let started = ProcessInfo.processInfo.systemUptime
        task = recognizer.recognitionTask(with: buffer) { [weak self] result, error in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.utterance == token else { return }
                if let result, let next = self.matcher.receive(result.bestTranscription.formattedString) {
                    let update = self.moved
                    if self.matcher.ended { self.stop() }
                    update?(next)
                }
                guard self.utterance == token, result?.isFinal == true || error != nil else { return }
                // Rotate completed recognition requests and tolerate a timeout
                // after silence. Surface immediate failures instead of looping.
                let completed = result?.isFinal == true && result?.bestTranscription.formattedString.isEmpty == false
                if ProcessInfo.processInfo.systemUptime - started > 4 || completed {
                    self.endUtterance()
                    self.listen()
                } else {
                    self.fail("On-device speech stopped. Check Dictation and your microphone.")
                }
            }
        }
        do {
            audio.prepare()
            try audio.start()
        } catch {
            return fail("Couldn’t start the microphone. Check your sound input.")
        }
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: audio, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.utterance == token else { return }
                self.fail("Sound input changed. Start voice mode again.")
            }
        }
        let notify = ready
        ready = nil
        notify?()
    }

    private func endUtterance() {
        utterance = UUID()
        if let observer = configurationObserver {
            NotificationCenter.default.removeObserver(observer)
            configurationObserver = nil
        }
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
    }

    private func fail(_ message: String) {
        let notify = failed
        stop()
        notify?(message)
    }

    func stop() {
        session = UUID()
        endUtterance()
        recognizer = nil
        ready = nil
        moved = nil
        failed = nil
        matcher = VoiceMatcher(lines: [], from: 0)
    }
}
