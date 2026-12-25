import Cocoa
import Carbon

final class Cover: NSView {
    var dismiss: () -> Void = {}
    var color = NSColor.white { didSet { applyColor() } }
    var opacity: CGFloat = 1 { didSet { applyColor() } }

    private let edge: CGFloat = 10

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func applyColor() {
        window?.backgroundColor = color.withAlphaComponent(opacity)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        // Subtle border keeps white/transparent blocks visible on light backgrounds.
        NSColor.black.withAlphaComponent(0.12).setStroke()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        guard let panel = window else { return }
        let point = event.locationInWindow
        let start = NSEvent.mouseLocation
        let frame = panel.frame
        let left = point.x < edge
        let right = point.x > bounds.width - edge
        let bottom = point.y < edge
        let top = point.y > bounds.height - edge
        if !(left || right || bottom || top) {
            panel.performDrag(with: event)
            return
        }
        while let next = panel.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            let now = NSEvent.mouseLocation
            let dx = now.x - start.x, dy = now.y - start.y
            var rect = frame
            if left {
                rect.size.width = max(48, frame.width - dx)
                rect.origin.x = frame.maxX - rect.width
            }
            if right { rect.size.width = max(48, frame.width + dx) }
            if bottom {
                rect.size.height = max(48, frame.height - dy)
                rect.origin.y = frame.maxY - rect.height
            }
            if top { rect.size.height = max(48, frame.height + dy) }
            panel.setFrame(rect, display: true)
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
        let w = bounds.width, h = bounds.height, e = edge
        // Edges
        addCursorRect(NSRect(x: 0, y: e, width: e, height: max(0, h - 2 * e)), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: w - e, y: e, width: e, height: max(0, h - 2 * e)), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: e, y: 0, width: max(0, w - 2 * e), height: e), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: e, y: h - e, width: max(0, w - 2 * e), height: e), cursor: .resizeUpDown)
        // Corners (use crosshair as a clear "resize both" affordance on all macOS versions)
        let corner = NSCursor.crosshair
        addCursorRect(NSRect(x: 0, y: 0, width: e, height: e), cursor: corner)
        addCursorRect(NSRect(x: w - e, y: 0, width: e, height: e), cursor: corner)
        addCursorRect(NSRect(x: 0, y: h - e, width: e, height: e), cursor: corner)
        addCursorRect(NSRect(x: w - e, y: h - e, width: e, height: e), cursor: corner)
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()

        let colorHeader = menu.addItem(withTitle: "Color", action: nil, keyEquivalent: "")
        colorHeader.isEnabled = false
        let palette: [(String, NSColor)] = [
            ("White", .white), ("Black", .black), ("Gray", .gray),
            ("Blue", .systemBlue), ("Green", .systemGreen), ("Pink", .systemPink), ("Yellow", .systemYellow)
        ]
        for (title, shade) in palette {
            let item = menu.addItem(withTitle: title, action: #selector(pickColor(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = shade
            item.state = color.isClose(to: shade) ? .on : .off
            item.image = swatch(shade)
        }

        menu.addItem(.separator())
        let opacityHeader = menu.addItem(withTitle: "Opacity", action: nil, keyEquivalent: "")
        opacityHeader.isEnabled = false
        for value in [100, 80, 60, 40] {
            let item = menu.addItem(withTitle: "\(value)%", action: #selector(pickOpacity(_:)), keyEquivalent: "")
            item.target = self
            item.tag = value
            item.state = Int((opacity * 100).rounded()) == value ? .on : .off
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Remove Block", action: #selector(removeBlock), keyEquivalent: "").target = self
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func swatch(_ shade: NSColor) -> NSImage {
        NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            shade.setFill()
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            circle.fill()
            NSColor.gray.withAlphaComponent(0.7).setStroke()
            circle.stroke()
            return true
        }
    }

    @objc func pickColor(_ sender: NSMenuItem) {
        guard let shade = sender.representedObject as? NSColor else { return }
        color = shade
        App.shared?.lastColor = shade
    }

    @objc func pickOpacity(_ sender: NSMenuItem) {
        opacity = CGFloat(sender.tag) / 100.0
        App.shared?.lastOpacity = opacity
    }

    @objc func removeBlock() { dismiss() }
}

private extension NSColor {
    func isClose(to other: NSColor) -> Bool {
        guard let a = usingColorSpace(.sRGB), let b = other.usingColorSpace(.sRGB) else { return self == other }
        return abs(a.redComponent - b.redComponent) < 0.01
            && abs(a.greenComponent - b.greenComponent) < 0.01
            && abs(a.blueComponent - b.blueComponent) < 0.01
            && abs(a.alphaComponent - b.alphaComponent) < 0.01
    }
}

final class App: NSObject, NSApplicationDelegate {
    static weak var shared: App?

    var panels = [NSPanel]()
    var status: NSStatusItem!
    var hotKey: EventHotKeyRef?
    var lastColor: NSColor = .white
    var lastOpacity: CGFloat = 1
    private var nextCascade = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        App.shared = self
        NSApp.setActivationPolicy(.accessory)

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = status.button {
            if let image = NSImage(systemSymbolName: "square.on.square.fill", accessibilityDescription: "Screenblocker") {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "▢"
            }
            button.toolTip = "Screenblocker — cover distractions on your screen"
        }

        let menu = NSMenu()
        status.menu = menu

        // Global hotkey: Cmd+Return
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { App.shared?.newBlock() }
            return noErr
        }, 1, &type, nil, nil)
        let registered = installed == noErr && RegisterEventHotKey(
            UInt32(kVK_Return), UInt32(cmdKey),
            EventHotKeyID(signature: 0x53424C4B, id: 1),
            GetApplicationEventTarget(), 0, &hotKey
        ) == noErr

        let newItem = NSMenuItem(title: "New Block", action: #selector(newBlock), keyEquivalent: "")
        newItem.target = self
        if registered {
            newItem.keyEquivalent = "\r"
            newItem.keyEquivalentModifierMask = [.command]
        } else {
            newItem.title = "New Block (shortcut unavailable)"
        }
        menu.addItem(newItem)

        let removeAll = NSMenuItem(title: "Remove All Blocks", action: #selector(clear), keyEquivalent: "")
        removeAll.target = self
        menu.addItem(removeAll)

        menu.addItem(.separator())
        let hint1 = menu.addItem(withTitle: "Drag to move • Drag edges/corners to resize", action: nil, keyEquivalent: "")
        hint1.isEnabled = false
        let hint2 = menu.addItem(withTitle: "Right-click a block for color, opacity, or removal", action: nil, keyEquivalent: "")
        hint2.isEnabled = false

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Screenblocker", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc func newBlock() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let width: CGFloat = 320
        let height: CGFloat = 180
        let cascade = CGFloat(nextCascade % 6) * 24
        nextCascade += 1
        let originX = max(area.minX, min(area.maxX - width, mouse.x - width / 2 + cascade))
        let originY = max(area.minY, min(area.maxY - height, mouse.y - height / 2 - cascade))
        let rect = NSRect(x: originX, y: originY, width: width, height: height)

        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hasShadow = false
        panel.isOpaque = false
        panel.backgroundColor = lastColor.withAlphaComponent(lastOpacity)

        let cover = Cover(frame: NSRect(origin: .zero, size: rect.size))
        cover.autoresizingMask = [.width, .height]
        cover.color = lastColor
        cover.opacity = lastOpacity
        cover.dismiss = { [weak self, weak panel] in
            panel?.orderOut(nil)
            self?.panels.removeAll { $0 === panel }
        }
        panel.contentView = cover

        panels.append(panel)
        panel.orderFrontRegardless()
    }

    @objc func clear() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKey { UnregisterEventHotKey(hotKey) }
    }
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.run()
