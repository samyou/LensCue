import AppKit
import CoreGraphics

/// A local-keyboard overlay that stays with the camera, even when the editor
/// or the foreground video app is on another display.
final class CameraPanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?
    var onScroll: ((NSEvent) -> Void)?
    private var requestedSize: NSSize = .zero

    init() {
        super.init(contentRect: .zero,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isMovable = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications,
                              .fullScreenAuxiliary, .ignoresCycle]
        NotificationCenter.default.addObserver(
            self, selector: #selector(reposition),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func present(size: NSSize) {
        resizeOverlay(to: size)
        makeKeyAndOrderFront(nil)
    }

    func resizeOverlay(to size: NSSize) {
        requestedSize = size
        reposition()
    }

    private var cameraScreen: NSScreen? {
        NSScreen.screens.first { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { return false }
            return CGDisplayIsBuiltin(number.uint32Value) != 0
        } ?? NSScreen.main ?? NSScreen.screens.first
    }

    @objc private func reposition() {
        guard requestedSize != .zero, let display = cameraScreen else { return }
        // visibleFrame also excludes the menu bar and Dock, which would shift
        // the reader off the camera axis or lower it as the menu bar appears.
        let bounds = display.frame
        let top = bounds.maxY - display.safeAreaInsets.top
        let width = min(requestedSize.width, bounds.width)
        let height = min(requestedSize.height, top - bounds.minY)
        let target = NSRect(x: bounds.midX - width / 2, y: top - height,
                            width: width, height: height)
        let aligned = display.backingAlignedRect(target, options: .alignAllEdgesNearest)
        if frame != aligned { setFrame(aligned, display: true) }
    }

    // The height of the menu bar is not a placement constraint for this panel.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown:
            if onKey?(event) == true { return }
        case .scrollWheel:
            if let onScroll { onScroll(event); return }
        case .leftMouseDown:
            if !isKeyWindow { makeKey() }
        default:
            break
        }
        super.sendEvent(event)
    }
}
