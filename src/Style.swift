import AppKit

extension NSColor {
    convenience init(_ hex: Int, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255,
                  green: CGFloat(hex >> 8 & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

enum Ink {
    static let paper = NSColor(0x1e2024)
    static let field = NSColor(0x131518)
    static let edge = NSColor(0x383b40)
    static let control = NSColor(0x303338)
    static let main = NSColor(0xf3f5f7)
    static let sub = NSColor(0xaab0b9)
    static let mint = NSColor(0x8aefd1)
    static let onMint = NSColor(0x072d24)
}

func systemFont(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
    .systemFont(ofSize: size, weight: weight)
}

func textWidth(_ text: String, font: NSFont) -> CGFloat {
    ceil((text as NSString).size(withAttributes: [.font:font]).width)
}

func write(_ text: String, _ rect: NSRect, _ font: NSFont, _ color: NSColor, align: NSTextAlignment = .left) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = .byTruncatingTail
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
    let height = (text as NSString).size(withAttributes: attributes).height
    (text as NSString).draw(in: NSRect(x: rect.minX, y: floor(rect.midY - height/2), width: rect.width, height: height+2), withAttributes: attributes)
}

func symbol(_ name: String, center: CGPoint, size: CGFloat, color: NSColor, weight: NSFont.Weight = .medium) {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
        .applying(.init(paletteColors: [color]))
    guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(config) else { return }
    let rect = NSRect(x: round(center.x-image.size.width/2), y: round(center.y-image.size.height/2),
                      width: image.size.width, height: image.size.height)
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

func box(_ rect: NSRect, _ radius: CGFloat, _ fill: NSColor, border: NSColor? = nil) {
    let p = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    fill.setFill()
    p.fill()
    if let border {
        let edge = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: radius-0.5, yRadius: radius-0.5)
        border.setStroke()
        edge.stroke()
    }
}

class Flipped: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class ActionButton: NSButton {
    enum Look { case primary, plain, soft, mint, panel, play }
    var look: Look
    var glyph: String? { didSet { needsDisplay = true } }
    var caption: String { didSet { needsDisplay = true } }
    var drop: Bool
    var size: CGFloat
    var click: (() -> Void)?
    private var hover = false
    private var region: NSTrackingArea?
    override var isFlipped: Bool { true }

    init(_ name: String, icon: String? = nil, look: Look = .plain, size: CGFloat = 14, drop: Bool = false, hint: String = "") {
        caption = name
        glyph = icon
        self.look = look
        self.size = size
        self.drop = drop
        super.init(frame: .zero)
        isBordered = false
        title = ""
        focusRingType = .none
        setButtonType(.momentaryChange)
        target = self
        action = #selector(runAction)
        describe(hint.isEmpty ? name : hint)
    }
    required init?(coder: NSCoder) { fatalError() }
    func describe(_ value: String) {
        toolTip = value
        setAccessibilityLabel(value)
    }
    @objc private func runAction() { click?() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let region { removeTrackingArea(region) }
        let item = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited], owner: self, userInfo: nil)
        addTrackingArea(item)
        region = item
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        let primary = look == .primary || look == .play
        let base: NSColor = primary ? Ink.mint : (look == .soft ? Ink.control : .clear)
        let foreground = primary ? Ink.onMint : (look == .mint ? Ink.mint : (look == .plain ? Ink.sub : Ink.main))
        let color: NSColor = isEnabled ? foreground : foreground.withAlphaComponent(0.6)
        let radius: CGFloat = look == .play ? bounds.height / 2 : (look == .primary ? 12 : 9)
        box(bounds, radius, isEnabled ? base : base.withAlphaComponent(0.47))
        if isEnabled && (hover || isHighlighted || window?.firstResponder === self) {
            box(bounds, radius, (isHighlighted ? NSColor.black : NSColor.white).withAlphaComponent(isHighlighted ? 0.16 : 0.09))
        }
        let font = systemFont(size, primary ? .bold : .medium)
        let w = textWidth(caption, font: font)
        let iconSpace = (glyph == nil || caption.isEmpty) ? 0 : size + 9
        let arrowSpace: CGFloat = drop ? 18 : 0
        let x = round(bounds.midX - (w + iconSpace + arrowSpace)/2)
        if let glyph {
            symbol(glyph, center: CGPoint(x: caption.isEmpty ? bounds.midX : x+size/2, y: bounds.midY),
                   size: size, color: color, weight: primary ? .semibold : .medium)
        }
        if !caption.isEmpty {
            write(caption, NSRect(x: x+iconSpace-1, y: 0, width: w+2, height: bounds.height), font, color, align: .center)
        }
        if drop {
            symbol("chevron.down", center: CGPoint(x: x+iconSpace+w+12, y: bounds.midY+1), size: 9, color: Ink.sub, weight: .bold)
        }
    }
}

enum Mode: String, CaseIterable {
    case timed = "Auto scroll", manual = "Manual", voice = "Follow voice"
    var icon: String {
        switch self {
        case .timed: return "arrow.up.to.line"
        case .manual: return "hand.draw"
        case .voice: return "waveform"
        }
    }
}
