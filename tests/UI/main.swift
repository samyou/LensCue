import AppKit

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String, line: Int = #line) { description = "line \(line): \(message)" }
}

private func check(_ result: Bool, _ message: String, line: Int = #line) throws {
    if !result { throw TestFailure(message, line: line) }
}

@MainActor
private func runSmoke() throws {
    _ = NSApplication.shared
    try check(Bundle.main.bundleIdentifier == nil, "Run as a standalone binary to avoid the app's saved preferences")
    let app = Prompter()
    defer {
        app.panel.orderOut(nil)
        app.editor.orderOut(nil)
    }

    func flow() throws -> ScriptFlow {
        guard let current = app.flow else { throw TestFailure("Expected an active script") }
        return current
    }

    func key(_ code: UInt16, _ text: String) throws {
        let flags: NSEvent.ModifierFlags = (123...126).contains(code) ? [.function, .numericPad] : []
        guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: app.panel.windowNumber,
                    context: nil, characters: text, charactersIgnoringModifiers: text,
                    isARepeat: false, keyCode: code)
        else { throw TestFailure("Could not synthesize key \(code)") }
        try check(app.key(event), "Unhandled key \(code)")
    }

    // Advance the controller synchronously, with no sleeps or system-wide key events.
    func advance(_ seconds: Int) {
        for _ in 0..<(60 * seconds) { app.tick(1.0 / 60.0) }
    }

    func load(_ text: String) {
        app.editor.input.string = text
        app.editor.input.didChangeText()
        app.start()
    }

    let script = (1...12).map { "Take \($0). Keep your eyes near the camera and speak at your own pace." }.joined(separator: "\n")
    load(script)
    try check(app.panel.isVisible && !app.editor.isVisible, "Start should switch from the editor to the camera panel")
    try check(try flow().progress == 0, "A new script must begin at the top")
    guard let screen = app.panel.screen else { throw TestFailure("No screen for the camera panel") }
    let inset = screen.frame.maxY - app.panel.frame.maxY
    try check(abs(app.panel.frame.midX - screen.frame.midX) <= 1, "Panel must be horizontally centered")
    try check((-1...max(45, screen.safeAreaInsets.top + 12)).contains(inset), "Unexpected gap above panel: \(inset) pt")
    print("PASS  Start and camera placement, top inset \(inset) pt")

    advance(5)
    let initial = try flow().position
    try check(app.playing && initial > 0, "Automatic scrolling did not advance")
    try key(49, " ")
    advance(2)
    try check(!app.playing, "Space should pause")
    try check(try flow().position == initial, "Scroll drifted during pause")
    let originalWPM = app.wpm
    try key(124, "\u{F703}")
    try check(app.wpm > originalWPM, "Right arrow should increase the pace")
    try key(123, "\u{F702}")
    try check(app.wpm == originalWPM, "Left arrow should restore the pace")
    print("PASS  Automatic advance, pause and speed shortcuts")

    app.seek(0)
    try key(126, "\u{F700}")
    try check(try flow().position == 0, "Moving back at the start must stay at zero")
    try key(125, "\u{F701}")
    try check(try flow().position == 1, "Down arrow should advance one line")
    try key(126, "\u{F700}")
    try check(try flow().position == 0, "Up arrow should return one line")
    try key(49, " ")
    try check(app.playing, "Space should resume")
    app.step(2)
    advance(1)
    try check(!app.playing, "A manual step should pause")
    try check(try flow().position == 2, "Manual line position did not hold")
    app.togglePlayback()
    app.seek(0.5)
    let mid = try flow().position
    try check(!app.playing, "Seeking should pause")
    try check(abs(try flow().progress - 0.5) < 0.001, "Seek did not reach halfway")
    advance(2)
    try check(try flow().position == mid, "Position changed after seek")
    print("PASS  Manual steps, bounds, resume and seek")

    app.seek(1)
    try check(try flow().ended, "Seek to end should complete the script")
    app.togglePlayback()
    try check(app.playing, "Play at the end should resume")
    try check(try flow().position == 0, "Play at the end should rewind")
    app.seek(0.75)
    app.restart()
    try check(app.playing, "Restart should resume")
    try check(try flow().position == 0, "Restart should rewind")
    advance(240)
    try check(try flow().ended, "Clock did not reach the end")
    try check(!app.playing, "Automatic scrolling must stop at the end")
    print("PASS  Completion, replay and restart")

    try key(53, "\u{1B}")
    try check(!app.panel.isVisible && app.editor.isVisible, "Escape should reopen the editor")
    try check(app.editor.input.string == script, "Returning to edit changed the script")
    load("Second take.")
    try check(try flow().lines == ["Second take."], "Updated text did not replace the original script")
    try check(try flow().position == 0, "Updated text retained a previous position")
    app.edit()
    try check(!app.playing && !app.panel.isVisible, "Edit should stop and dismiss the reader")
    print("PASS  Edit, replace and start again")
}

do {
    try MainActor.assumeIsolated { try runSmoke() }
} catch {
    fputs("FAIL  \(error)\n", stderr)
    exit(1)
}
