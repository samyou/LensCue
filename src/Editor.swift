import AppKit

final class ScriptInput: NSTextView {
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty {
            write("Paste or type your script here…", NSRect(x: 21, y: 16, width: bounds.width-42, height: 27),
                  systemFont(18), NSColor(0x868d96))
        }
    }
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}

final class Desk: Flipped {
    var words = 0
    var wpm = 140
    var timed = true
    var voice = false
    var notice: String?
    var field: NSRect { NSRect(x: 26, y: 108, width: bounds.width-52, height: bounds.height-208) }
    override func draw(_ dirtyRect: NSRect) {
        Ink.paper.setFill()
        bounds.fill()
        box(field, 14, Ink.field, border: Ink.edge)
        let x = bounds.midX-44
        symbol("text.line.first.and.arrowtriangle.forward", center: CGPoint(x: x+9, y: 24), size: 16, color: Ink.mint, weight: .semibold)
        write("LensCue", NSRect(x: x+25, y: 10, width: 80, height: 28), systemFont(15,.semibold), Ink.main)
        write("Your script", NSRect(x: 28, y: 54, width: 230, height: 40), systemFont(25, .bold), Ink.main)
        Ink.edge.setFill()
        NSRect(x: 45, y: field.maxY-45, width: field.width-38, height: 1).fill()
        let seconds = Int(ceil(Double(words) * 60 / Double(wpm)))
        let count = "\(words.formatted()) " + (words == 1 ? "word" : "words")
        let t = String(format: "%d:%02d", seconds / 60, seconds % 60)
        let footer = NSRect(x: 47, y: field.maxY-44, width: field.width-200, height: 44)
        write(notice ?? (timed ? count + "    ·    " + t : count), footer, systemFont(13, .medium), notice == nil ? Ink.sub : Ink.mint)
        if timed {
            box(NSRect(x: 177, y: bounds.height-73, width: 163, height: 44), 9, Ink.control)
            write("\(wpm) wpm", NSRect(x: 214, y: bounds.height-73, width: 89, height: 44),
                  NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium), Ink.main, align: .center)
        } else {
            write(voice ? "On-device speech" : "Scroll or use ↑ ↓", NSRect(x: 186, y: bounds.height-73, width: 148, height: 44),
                  systemFont(14, .medium), Ink.sub, align: .center)
        }
    }
}

final class EditorWindow: NSWindow, NSTextViewDelegate {
    let input = ScriptInput()
    private let desk = Desk()
    private let scroll = NSScrollView()
    let startButton = ActionButton("Start", icon: "play.fill", look: .primary, size: 16, hint: "Start reading (⌘ Return)")
    let modeButton = ActionButton("Auto scroll", icon: Mode.timed.icon, look: .soft, drop: true, hint: "Choose how the script moves")
    let fontButton = ActionButton("26 pt", icon: "textformat.size", look: .soft, drop: true, hint: "Reading text size")
    let minus = ActionButton("", icon: "minus", size: 13, hint: "Slower")
    let plus = ActionButton("", icon: "plus", size: 13, hint: "Faster")
    let help = ActionButton("", icon: "questionmark.circle", size: 16, hint: "How to use LensCue")
    private let paste = ActionButton("Paste", icon: "doc.on.clipboard", look: .soft, size: 13, hint: "Paste plain text at the cursor")
    private let clear = ActionButton("", icon: "trash", size: 15, hint: "Clear script (⌘ Z to undo)")
    private let sample = ActionButton("Try a sample", look: .mint, size: 13)
    var onChange: (() -> Void)?
    private var noticeID = 0

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 678, height: 556),
                   styleMask: [.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
                   backing: .buffered, defer: false)
        title = "LensCue"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        minSize = NSSize(width: 646, height: 398)
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = Ink.paper
        contentView = desk
        center()
        let h = desk.bounds.height
        let w = desk.bounds.width
        func place(_ v: NSView, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, right: Bool = false, bottom: Bool = false) {
            v.frame = NSRect(x: x, y: y, width: width, height: height)
            v.autoresizingMask = [right ? .minXMargin : .maxXMargin, bottom ? .minYMargin : .maxYMargin]
            desk.addSubview(v)
        }
        place(help, w-56, 9, 32, 30, right: true)
        place(paste, w-114, 58, 88, 33, right: true)
        place(clear, w-157, 58, 33, 33, right: true)
        place(sample, w-145, h-137, 108, 30, right: true, bottom: true)
        place(modeButton, 26, h-73, 140, 44, bottom: true)
        place(minus, 178, h-72, 39, 42, bottom: true)
        place(plus, 300, h-72, 39, 42, bottom: true)
        place(fontButton, 351, h-73, 111, 44, bottom: true)
        place(startButton, w-168, h-74, 142, 46, right: true, bottom: true)
        let field = desk.field
        scroll.frame = NSRect(x: field.minX+2, y: field.minY+4, width: field.width-4, height: field.height-51)
        scroll.autoresizingMask = [.width,.height]
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        desk.addSubview(scroll)
        input.isRichText = false
        input.importsGraphics = false
        input.allowsUndo = true
        input.isAutomaticQuoteSubstitutionEnabled = false
        input.isAutomaticDashSubstitutionEnabled = false
        input.isAutomaticTextReplacementEnabled = false
        input.isContinuousSpellCheckingEnabled = false
        input.isGrammarCheckingEnabled = false
        input.isAutomaticSpellingCorrectionEnabled = false
        input.isHorizontallyResizable = false
        input.isVerticallyResizable = true
        input.drawsBackground = false
        input.textContainerInset = NSSize(width: 14, height: 14)
        input.textContainer?.widthTracksTextView = true
        input.minSize = NSSize(width: 0, height: 0)
        input.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        input.autoresizingMask = [.width]
        input.frame = NSRect(origin: .zero, size: scroll.contentSize)
        input.font = systemFont(18)
        input.insertionPointColor = Ink.mint
        input.textColor = Ink.main
        input.setAccessibilityLabel("Your script")
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 6
        input.defaultParagraphStyle = para
        input.typingAttributes = [.font: systemFont(18), .foregroundColor: Ink.main, .paragraphStyle: para]
        input.delegate = self
        scroll.documentView = input
        initialFirstResponder = input
        paste.click = { [weak self] in
            guard let self else { return }
            makeFirstResponder(input)
            guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
                notify("Copy some text first.")
                return
            }
            input.insertText(text, replacementRange: input.selectedRange())
        }
        sample.click = { [weak self] in
            self?.replace("""
            Look straight ahead, just under the camera.

            This is where your words will appear. Take a breath, relax your shoulders, and speak as if you were talking to a friend.

            Tap the space bar to pause. Tap it again when you’re ready to keep going.

            To change your pace, use the left and right arrow keys. To move one line at a time, use the up and down arrows.

            When you’re done, press Escape to return to your script.
            """)
        }
        clear.click = { [weak self] in self?.replace("") }
        refresh()
    }
    func replace(_ script: String) {
        makeFirstResponder(input)
        input.insertText(script, replacementRange: NSRange(location: 0, length: input.string.utf16.count))
        input.setSelectedRange(NSRange(location: 0, length: 0))
        input.scrollRangeToVisible(input.selectedRange())
    }
    func textDidChange(_ notification: Notification) { refresh(); onChange?() }
    func refresh() {
        let s = input.string
        let empty = s.allSatisfy { $0.isWhitespace }
        startButton.isEnabled = !empty
        sample.isHidden = !empty
        clear.isHidden = empty
        desk.notice = nil
        var count = 0
        (s as NSString).enumerateSubstrings(in: NSRange(location: 0, length: s.utf16.count), options: [.byWords, .substringNotRequired]) { _,_,_,_ in count += 1 }
        desk.words = count
        desk.needsDisplay = true
        input.needsDisplay = true
    }
    func notify(_ message: String) {
        desk.notice = message
        desk.needsDisplay = true
        noticeID += 1
        let id = noticeID
        DispatchQueue.main.asyncAfter(deadline: .now()+2.5) { [weak self] in
            guard let self, id == noticeID else { return }
            desk.notice = nil
            desk.needsDisplay = true
        }
    }
    func configure(mode: Mode, wpm: Int, points: Int) {
        modeButton.caption = mode.rawValue
        modeButton.glyph = mode.icon
        fontButton.caption = "\(points) pt"
        desk.timed = mode == .timed
        desk.voice = mode == .voice
        desk.wpm = wpm
        minus.isHidden = !desk.timed
        plus.isHidden = !desk.timed
        minus.isEnabled = wpm > 40
        plus.isEnabled = wpm < 320
        desk.needsDisplay = true
    }
}
