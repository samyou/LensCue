import AppKit

@MainActor
final class Prompter: NSObject, NSApplicationDelegate {
    let editor = EditorWindow()
    let panel = CameraPanel()
    let reader = Reader(frame: .zero)
    private let speech = VoiceFollower()
    private var speechTarget = 0.0
    private var ready = false
    private var timer: Timer?
    private var lastFrame = 0.0
    private var delay = 0.0
    private let preferences: UserDefaults? = Bundle.main.bundleIdentifier == nil ? nil : .standard
    private(set) var flow: ScriptFlow?
    private(set) var playing = false
    private(set) var wpm = 140.0
    var mode = Mode.timed
    var points = 26
    private let sizes = [18, 22, 26, 30, 34, 38, 42]
    override init() {
        super.init()
        if let pace = preferences?.integer(forKey: "pace"), (40...320).contains(pace) { wpm = Double(pace) }
        if let size = preferences?.integer(forKey: "size"), sizes.contains(size) { points = size }
        panel.contentView = reader
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.title = "LensCue Reader"
        panel.onKey = { [weak self] in self?.key($0) ?? false }
        panel.onScroll = { [weak self] event in
            guard let self, event.scrollingDeltaY != 0, event.momentumPhase.isEmpty else { return }
            if event.hasPreciseScrollingDeltas {
                step(-event.scrollingDeltaY / (Double(points)*1.46))
            } else {
                line(event.scrollingDeltaY < 0 ? 1 : -1)
            }
        }
        editor.startButton.click = { [weak self] in self?.start() }
        editor.modeButton.click = { [weak self] in self?.showModes() }
        editor.fontButton.click = { [weak self] in self?.showSizes() }
        editor.help.click = { [weak self] in self?.showHelp() }
        editor.minus.click = { [weak self] in self?.pace(-10) }
        editor.plus.click = { [weak self] in self?.pace(10) }
        reader.play.click = { [weak self] in self?.togglePlayback() }
        reader.reset.click = { [weak self] in self?.restart() }
        reader.edit.click = { [weak self] in self?.edit() }
        reader.back.click = { [weak self] in self?.line(-1) }
        reader.next.click = { [weak self] in self?.line(1) }
        reader.slower.click = editor.minus.click
        reader.faster.click = editor.plus.click
        reader.onToggle = reader.play.click
        reader.onSeek = { [weak self] in self?.seek($0) }
        reader.onDragLine = { [weak self] target in
            guard let self, let flow else { return }
            step(target - flow.displayPosition)
        }
        updateEditor()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        edit()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.isVisible { panel.makeKeyAndOrderFront(nil) } else { edit() }
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { pause() }

    func updateEditor() {
        editor.configure(mode: mode, wpm: Int(wpm), points: points)
    }
    private func pace(_ change: Double) {
        guard mode != .voice else { return }
        wpm = min(320, max(40, wpm + change))
        preferences?.set(Int(wpm), forKey: "pace")
        updateEditor()
        render()
    }

    @objc func start() {
        guard !panel.isVisible else { return }
        let script = editor.input.string
        guard !script.allSatisfy({ $0.isWhitespace }) else {
            editor.makeFirstResponder(editor.input)
            editor.notify("Paste or type a script to start.")
            return
        }
        let font = systemFont(CGFloat(points), .semibold)
        let next = ScriptFlow(text: script, font: font, width: Reader.column)
        guard !next.lines.isEmpty else { return }
        flow = next
        reader.prepare(font)
        editor.orderOut(nil)
        panel.present(size: reader.frame.size)
        if mode != .manual { resume(leadIn: true) }
        else { render() }
    }
    @objc func edit() {
        pause()
        flow = nil
        panel.orderOut(nil)
        updateEditor()
        editor.makeKeyAndOrderFront(nil)
        editor.makeFirstResponder(editor.input)
        if preferences != nil { NSApp.activate() }
    }
    private func resume(leadIn: Bool = false) {
        guard let flow, !flow.ended else { return }
        playing = true
        ready = false
        delay = leadIn && mode != .voice ? 1.35 : 0
        if mode == .voice {
            speechTarget = flow.position
            speech.start(lines: flow.lines, from: Int(flow.displayPosition.rounded()), onReady: { [weak self] in
                self?.ready = true
                self?.render()
            }, onPosition: { [weak self] value in
                self?.speechTarget = value
            }, onError: { [weak self] message in self?.voiceError(message) })
        }
        guard playing else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        let clock = Timer(timeInterval: 1.0/60, target: self, selector: #selector(frame), userInfo: nil, repeats: true)
        clock.tolerance = 0.002
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
        render()
    }
    private func pause() {
        timer?.invalidate()
        timer = nil
        if mode == .voice { speech.stop() }
        playing = false
        delay = 0
    }
    @objc private func frame() {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - lastFrame
        lastFrame = now
        tick(min(elapsed, 0.2))
    }
    func tick(_ seconds: Double) {
        guard playing, seconds > 0 else { return }
        let consumed = min(delay, seconds)
        delay -= consumed
        let dt = seconds - consumed
        guard dt > 0 else { return }
        if mode == .voice {
            let distance = speechTarget - (flow?.position ?? 0)
            guard distance > 0 else { return }
            flow?.move(lines: distance < 0.002 ? distance : distance*(1-exp(-dt*14)))
        } else {
            flow?.advance(seconds: dt, wpm: wpm)
        }
        if flow?.ended == true { pause() }
        render()
    }
    func render() {
        if let flow { reader.update(flow: flow, playing: playing, wpm: Int(wpm), voice: mode == .voice, ready: ready) }
    }
    func togglePlayback() {
        if playing { pause(); render() }
        else if flow?.ended == true { restart(forcePlay: true) }
        else { resume() }
    }
    func restart(forcePlay: Bool = false) {
        let autoplay = forcePlay || mode != .manual || playing
        pause()
        flow?.seek(progress: 0)
        if autoplay { resume(leadIn: true) } else { render() }
    }
    func step(_ delta: Double) {
        if playing { pause() }
        flow?.move(lines: delta)
        render()
    }
    private func line(_ count: Int) {
        guard let pos = flow?.displayPosition else { return }
        let delta = count > 0 ? floor(pos+0.001)+Double(count)-pos : ceil(pos-0.001)+Double(count)-pos
        step(delta)
    }
    func seek(_ fraction: Double) {
        if playing { pause() }
        flow?.seek(progress: fraction)
        render()
    }
    func key(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.control,.option,.command]).isEmpty else { return false }
        switch event.keyCode {
        case 49: if !event.isARepeat { togglePlayback() }
        case 53: edit()
        case 123: pace(-10)
        case 124: pace(10)
        case 125: line(1)
        case 126: line(-1)
        case 115: seek(0)
        case 119: seek(1)
        case 116: line(-3)
        case 121: line(3)
        default: return false
        }
        return true
    }
    private func voiceError(_ message: String) {
        pause()
        render()
        let dialog = NSAlert()
        dialog.messageText = "Voice following paused"
        dialog.informativeText = message
        dialog.addButton(withTitle: "Use Auto Scroll")
        dialog.addButton(withTitle: "Back to Script")
        NSApp.activate()
        if dialog.runModal() == .alertFirstButtonReturn {
            mode = .timed
            panel.makeKeyAndOrderFront(nil)
            resume(leadIn: true)
        } else { edit() }
    }

    private func popup(button: ActionButton, items: [String], current: String, select: Selector) {
        let menu = NSMenu()
        for (index,title) in items.enumerated() {
            let item = menu.addItem(withTitle: title, action: select, keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = title == current ? .on : .off
        }
        menu.minimumWidth = button.bounds.width
        menu.popUp(positioning: nil, at: NSPoint(x: 0,y: button.bounds.height+5), in: button)
    }
    private func showModes() {
        popup(button: editor.modeButton, items: Mode.allCases.map(\.rawValue), current: mode.rawValue, select: #selector(setMode(_:)))
    }
    @objc private func setMode(_ item: NSMenuItem) {
        mode = Mode.allCases[item.tag]
        updateEditor()
        if mode == .voice { editor.notify("Uses your microphone for on-device speech recognition.") }
    }
    private func showSizes() {
        popup(button: editor.fontButton, items: sizes.map { "\($0) pt" }, current: "\(points) pt", select: #selector(setSize(_:)))
    }
    @objc private func setSize(_ item: NSMenuItem) {
        points = sizes[item.tag]
        preferences?.set(points, forKey: "size")
        updateEditor()
    }
    @objc private func showHelp() {
        let info = NSAlert()
        info.messageText = "Reading under the camera"
        info.informativeText = """
        Paste your script and press Start (⌘ Return). Read the bright line between the green markers.

        Auto scroll moves at your chosen words per minute. Manual waits for you to scroll or use the arrows. Follow voice uses on-device speech recognition where available.

        Space or click the text     Pause or resume
        ↑ / ↓     Move one line and pause
        ← / →     Change speed by 10 wpm
        Esc     Return to your script

        Drag the text or progress bar to move around. If another app has focus, click the reader to use keyboard controls again.

        Your script stays in memory until you quit.
        """
        info.addButton(withTitle: "Done")
        info.beginSheetModal(for: editor)
    }

    private func buildMenu() {
        let bar = NSMenu()
        func section(_ name: String) -> NSMenu {
            let head = NSMenuItem()
            bar.addItem(head)
            let list = NSMenu(title: name)
            head.submenu = list
            return list
        }
        let app = section("LensCue")
        app.addItem(withTitle: "About LensCue", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide LensCue", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit LensCue", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let file = section("Script")
        file.addItem(withTitle: "Start", action: #selector(start), keyEquivalent: "\r").target = self
        file.addItem(withTitle: "Edit Script", action: #selector(edit), keyEquivalent: "e").target = self
        file.addItem(withTitle: "Close", action: #selector(closeWindow), keyEquivalent: "w").target = self
        let edit = section("Edit")
        for (title,action,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            if title == "Cut" { edit.addItem(.separator()) }
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let help = section("Help")
        help.addItem(withTitle: "LensCue Help", action: #selector(helpMenu), keyEquivalent: "?").target = self
        NSApp.mainMenu = bar
    }
    @objc private func closeWindow() {
        if panel.isVisible { edit() } else { editor.performClose(nil) }
    }
    @objc private func helpMenu() {
        if !editor.isVisible { edit() }
        showHelp()
    }
}
