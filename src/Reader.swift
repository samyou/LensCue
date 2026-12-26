import AppKit

final class Reader: Flipped {
    static let width: CGFloat = 454
    static let column: CGFloat = width - 72
    let play = ActionButton("", icon: "pause.fill", look: .play, size: 14, hint: "Pause (Space)")
    let reset = ActionButton("", icon: "arrow.counterclockwise", look: .panel, size: 15, hint: "Restart")
    let back = ActionButton("", icon: "chevron.up", look: .panel, size: 14, hint: "Previous line (↑)")
    let next = ActionButton("", icon: "chevron.down", look: .panel, size: 14, hint: "Next line (↓)")
    let slower = ActionButton("", icon: "minus", look: .panel, size: 13, hint: "Slower (←)")
    let faster = ActionButton("", icon: "plus", look: .panel, size: 13, hint: "Faster (→)")
    let edit = ActionButton("Edit", icon: "square.and.pencil", look: .panel, size: 13, hint: "Edit script (Esc)")
    private let strip = Flipped()
    private var flow: ScriptFlow?
    private var font = systemFont(26,.semibold)
    private var lineHeight: CGFloat = 38
    private var label = ""
    private var speaking = false
    var onSeek: ((Double) -> Void)?
    var onToggle: (() -> Void)?
    private var dragging = false
    private var dragStart: CGPoint?
    private var dragProgress = 0.0
    private var readingHeight: CGFloat { bounds.height-59 }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(strip)
        func place(_ v: ActionButton, _ x: CGFloat, _ w: CGFloat) {
            v.frame = NSRect(x: x, y: 0, width: w, height: 34)
            strip.addSubview(v)
        }
        place(reset, 10, 36)
        place(play, 51, 34)
        place(back, 97, 36)
        place(next, 135, 36)
        place(slower, 193, 35)
        place(faster, 310, 35)
        place(edit, 363, 79)
    }
    required init?(coder: NSCoder) { fatalError() }
    func prepare(_ font: NSFont) {
        self.font = font
        lineHeight = ceil(font.pointSize * 1.46)
        frame = NSRect(x: 0, y: 0, width: Self.width, height: ceil(lineHeight*3.38)+59)
        strip.frame = NSRect(x: 0, y: readingHeight+12, width: bounds.width, height: 34)
        dragging = false
        dragStart = nil
    }
    func update(flow: ScriptFlow, playing: Bool, wpm: Int, voice: Bool, ready: Bool) {
        self.flow = flow
        let glyph = playing ? "pause.fill" : (flow.ended ? "arrow.clockwise" : "play.fill")
        if play.glyph != glyph {
            play.glyph = glyph
            play.describe(playing ? "Pause (Space)" : (flow.ended ? "Replay (Space)" : "Resume (Space)"))
        }
        speaking = voice && playing && ready
        label = flow.ended ? "Finished" : voice ? (playing ? (ready ? "Listening" : "Starting…") : "Paused") : "\(wpm) wpm"
        for button in [slower, faster] where button.isHidden != (voice || flow.ended) { button.isHidden = voice || flow.ended }
        if slower.isEnabled != (wpm > 40) { slower.isEnabled = wpm > 40 }
        if faster.isEnabled != (wpm < 320) { faster.isEnabled = wpm < 320 }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let flow else { return }
        NSGraphicsContext.saveGraphicsState()
        let full = bounds.insetBy(dx: 0, dy: -20).offsetBy(dx: 0, dy: -20)
        let outline = NSBezierPath(roundedRect: full, xRadius: 20, yRadius: 20)
        outline.addClip()
        NSColor(0x090b0d).setFill()
        bounds.fill()
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: 0, y: 0, width: bounds.width, height: readingHeight-2).clip()
        let pos = flow.displayPosition
        let anchor = lineHeight*0.81
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        for i in max(0,Int(pos)-1)..<min(flow.lines.count,Int(pos)+5) {
            let y = anchor + (Double(i)-pos) * lineHeight
            let distance = (y-anchor)/lineHeight
            let alpha: CGFloat = distance < 0 ? max(0, 1 + distance*0.82) : max(0, min(1, 1.13-distance*0.377))
            if alpha < 0.01 { continue }
            let line = flow.lines[i] as NSString
            let s = line.size(withAttributes: attributes)
            line.draw(at: NSPoint(x: round(bounds.midX - s.width/2), y: y-s.height/2),
                      withAttributes: [.font: font, .foregroundColor: NSColor.white.withAlphaComponent(alpha)])
        }
        let bg = NSColor(0x090b0d)
        let fade = NSGradient(starting: bg, ending: bg.withAlphaComponent(0))!
        fade.draw(in: NSRect(x: 0, y: 0, width: bounds.width, height: lineHeight*0.34), angle: 90)
        fade.draw(in: NSRect(x: 0, y: readingHeight-lineHeight*0.66, width: bounds.width, height: lineHeight*0.66), angle: -90)
        NSGraphicsContext.restoreGraphicsState()
        for side in [1.0,-1.0] {
            let x = bounds.midX-side*(bounds.width/2-19)
            let path = NSBezierPath()
            path.move(to: NSPoint(x: x-side*3, y: anchor-5))
            path.line(to: NSPoint(x: x+side*4, y: anchor))
            path.line(to: NSPoint(x: x-side*3, y: anchor+5))
            path.close()
            Ink.mint.setFill()
            path.fill()
        }
        let track = NSRect(x: 19, y: readingHeight, width: bounds.width-38, height: 3)
        box(track, 1.5, Ink.edge)
        let length = track.width*flow.progress
        if length > 0 { box(NSRect(x: track.minX, y: track.minY, width: length, height: 3), 1.5, Ink.mint) }
        Ink.mint.setFill()
        NSBezierPath(ovalIn: NSRect(x: track.minX+length-4, y: track.midY-4, width: 8, height: 8)).fill()
        let ly = strip.frame.minY
        for x in [182,354] { box(NSRect(x: CGFloat(x), y: ly+8, width: 1, height: 18), 0, Ink.edge) }
        if speaking { symbol("waveform", center: NSPoint(x: 222,y: ly+17), size: 14, color: Ink.mint) }
        write(label, NSRect(x: 215+(speaking ? 10 : 0), y: ly, width: 107, height: 34), NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold), speaking || flow.ended ? Ink.mint : Ink.main, align: .center)
        NSGraphicsContext.restoreGraphicsState()
    }

    private func scrub(_ x: CGFloat) { onSeek?((x-19)/(bounds.width-38)) }
    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        dragging = abs(pt.y-readingHeight-1.5) < 11
        if dragging { scrub(pt.x) }
        else if pt.y < readingHeight {
            dragStart = pt
            dragProgress = flow?.position ?? 0
        }
    }
    var onDragLine: ((Double) -> Void)?
    private var moved = false
    override func mouseDragged(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if dragging { scrub(pt.x) }
        else if let origin = dragStart, moved || abs(origin.y-pt.y) >= 3 {
            moved = true
            onDragLine?(dragProgress+(origin.y-pt.y)/lineHeight)
        }
    }
    override func mouseUp(with event: NSEvent) {
        if !dragging && !moved && dragStart != nil { onToggle?() }
        dragging = false
        dragStart = nil
        moved = false
    }
}
