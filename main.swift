import Cocoa
import Carbon

final class Cover: NSView {
    var dismiss: () -> Void = {}
    var color = NSColor.white { didSet { window?.backgroundColor = color } }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        guard let panel = window else { return }
        let point = event.locationInWindow
        let start = NSEvent.mouseLocation
        let frame = panel.frame
        let left = point.x < 10, right = point.x > bounds.width - 10
        let bottom = point.y < 10, top = point.y > bounds.height - 10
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
                rect.size.width = max(32, frame.width - dx)
                rect.origin.x = frame.maxX - rect.width
            }
            if right { rect.size.width = max(32, frame.width + dx) }
            if bottom {
                rect.size.height = max(32, frame.height - dy)
                rect.origin.y = frame.maxY - rect.height
            }
            if top { rect.size.height = max(32, frame.height + dy) }
            panel.setFrame(rect, display: true)
        }
    }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
        for x in [CGFloat.zero, bounds.width - 10] {
            addCursorRect(NSRect(x:x,y:0,width:10,height:bounds.height), cursor:.resizeLeftRight)
        }
        for y in [CGFloat.zero, bounds.height - 10] {
            addCursorRect(NSRect(x:0,y:y,width:bounds.width,height:10), cursor:.resizeUpDown)
        }
    }
    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        let palette: [(String, NSColor)] = [("White",.white),("Black",.black),("Gray",.gray),
            ("Blue",.systemBlue),("Green",.systemGreen),("Pink",.systemPink),("Yellow",.systemYellow)]
        for (title, shade) in palette {
            let item = menu.addItem(withTitle:title, action:#selector(pick(_:)), keyEquivalent:"")
            item.target = self
            item.representedObject = shade
            item.state = color == shade ? .on : .off
            item.image = NSImage(size:NSSize(width:16,height:16), flipped:false) { rect in
                shade.setFill()
                let circle = NSBezierPath(ovalIn:rect.insetBy(dx:1,dy:1))
                circle.fill()
                NSColor.gray.setStroke()
                circle.stroke()
                return true
            }
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:"Remove Block", action:#selector(removeBlock), keyEquivalent:"").target = self
        NSMenu.popUpContextMenu(menu, with:event, for:self)
    }
    @objc func pick(_ sender: NSMenuItem) { if let shade = sender.representedObject as? NSColor { color = shade } }
    @objc func removeBlock() { dismiss() }
}

final class App: NSObject, NSApplicationDelegate {
    var panels = [NSPanel]()
    var status: NSStatusItem!
    var hotKey: EventHotKeyRef?
    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"square.on.square.fill", accessibilityDescription:"Screenblocker")
        let menu = NSMenu()
        status.menu = menu
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            DispatchQueue.main.async { (NSApp.delegate as? App)?.newBlock() }
            return noErr
        }, 1, &type, nil, nil)
        let registered = installed == noErr && RegisterEventHotKey(UInt32(kVK_Return), UInt32(cmdKey),
            EventHotKeyID(signature:0x53424C4B,id:1), GetApplicationEventTarget(), 0, &hotKey) == noErr
        menu.addItem(withTitle:registered ? "New Block    ⌘↩" : "New Block (shortcut unavailable)", action:#selector(newBlock), keyEquivalent:"").target = self
        menu.addItem(withTitle:"Remove All Blocks", action:#selector(clear), keyEquivalent:"").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle:"Drag to move • Drag edges to resize", action:nil, keyEquivalent:"")
        menu.addItem(withTitle:"Right-click for colors or removal", action:nil, keyEquivalent:"")
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit Screenblocker", action:#selector(NSApplication.terminate(_:)), keyEquivalent:"q")
    }
    @objc func newBlock() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let rect = NSRect(x:max(area.minX,min(area.maxX-300,mouse.x-150)),
                          y:max(area.minY,min(area.maxY-160,mouse.y-80)),width:300,height:160)
        let panel = NSPanel(contentRect:rect, styleMask:[.borderless,.nonactivatingPanel], backing:.buffered, defer:false)
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.hasShadow = false
        panel.backgroundColor = .white
        let cover = Cover(frame:NSRect(origin:.zero,size:rect.size))
        cover.autoresizingMask = [.width,.height]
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
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.run()
