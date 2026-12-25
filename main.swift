import Cocoa
import SwiftUI
import ScreenCaptureKit

@_silgen_name("_AXUIElementGetWindow")
func axWindowID(_ el: AXUIElement, _ id: inout CGWindowID) -> AXError

func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?
    AXUIElementCopyAttributeValue(el, name as CFString, &v)
    return v
}

@_silgen_name("CoreDockGetAutoHideEnabled")
func dockAutoHides() -> Bool
@_silgen_name("CoreDockSetAutoHideEnabled")
func setDockAutoHide(_ on: Bool)

// Keeps a hidden Dock on screen while previews are open, then puts it back
func holdDock(_ hold: Bool) {
    let d = UserDefaults.standard
    if hold && dockAutoHides() {
        d.set(true, forKey: "restoreAutoHide")
        setDockAutoHide(false)
    } else if !hold && d.bool(forKey: "restoreAutoHide") {
        setDockAutoHide(true)
        d.set(false, forKey: "restoreAutoHide")
    }
}

// True when only the wallpaper is showing (no normal window on screen)
func desktopIsClear() -> Bool {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
        kCGNullWindowID) as? [[String: Any]] ?? []
    return !list.contains { w in
        let box = w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
        return (w[kCGWindowLayer as String] as? Int) == 0
            && (w[kCGWindowAlpha as String] as? Double ?? 1) > 0
            && (box["Width"] ?? 0) > 100 && (box["Height"] ?? 0) > 100
    }
}

struct Item: Identifiable {
    let id: Int
    let title: String
    let ax: AXUIElement
    var image: NSImage?
}

final class Model: ObservableObject {
    @Published var items: [Item] = []
    @Published var shown = false
    @Published var hover: Int?
    @Published var overClose = false
    var icon = NSImage()
    var origin = CGPoint.zero
    var size = CGSize.zero
    var bottom: CGFloat = 0
}

struct Overlay: View {
    @ObservedObject var m: Model
    let pick: (Item) -> Void
    let close: () -> Void
    let remove: (Item) -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(m.shown ? 0.15 : 0.001)
                .onTapGesture { close() }
            ForEach(Array(m.items.enumerated()), id: \.element.id) { i, item in
                card(i, item)
            }
        }
    }

    var k: CGFloat {
        let fit: CGFloat = min(m.size.width / 1470, m.size.height / 956)
        return min(max(fit, 0.8), 1.8)
    }

    var columns: Int {
        let n: Double = Double(max(m.items.count, 1))
        return Int(ceil(n.squareRoot()))
    }

    var rows: Int {
        let n: Int = max(m.items.count, 1)
        return (n + columns - 1) / columns
    }

    var cardWidth: CGFloat {
        let byWidth: CGFloat = m.size.width * 0.9 / CGFloat(columns) - 30 * k
        let rowHeight: CGFloat = (m.bottom - 40) / CGFloat(rows)
        let byHeight: CGFloat = (rowHeight - 70 * k) / 0.62
        return min(340 * k, byWidth, byHeight)
    }

    func target(_ i: Int) -> CGPoint {
        let cellW: CGFloat = cardWidth + 30 * k
        let cellH: CGFloat = cardWidth * 0.62 + 70 * k
        let gridW: CGFloat = CGFloat(columns) * cellW
        let wanted: CGFloat = m.origin.x - gridW / 2
        let left: CGFloat = min(max(wanted, 10), m.size.width - gridW - 10)
        let top: CGFloat = m.bottom - CGFloat(rows) * cellH

        // The shorter row goes on top, and every row is centred (3 windows = triangle)
        let first: Int = m.items.count - (rows - 1) * columns
        var row = 0
        var place = i
        var inRow = first
        if i >= first {
            row = 1 + (i - first) / columns
            place = (i - first) % columns
            inRow = columns
        }
        let rowLeft: CGFloat = left + (gridW - CGFloat(inRow) * cellW) / 2
        let x: CGFloat = rowLeft + CGFloat(place) * cellW + cellW / 2
        let y: CGFloat = top + CGFloat(row) * cellH + cellH / 2 - 10 * k
        return CGPoint(x: x, y: y)
    }

    func label(_ i: Int, _ item: Item) -> some View {
        let selected: Bool = m.hover == item.id
        let back: Color = selected ? Color.accentColor : Color.black.opacity(0.7)
        return HStack {
            if i < 9 { Text("\(i + 1)").opacity(0.6) }
            Image(nsImage: m.icon).resizable().frame(width: 18 * k, height: 18 * k)
            Text(item.title).lineLimit(1)
        }
        .font(.system(size: 14 * k, weight: .semibold))
        .foregroundColor(.white)
        .padding(.horizontal, 10 * k)
        .padding(.vertical, 5 * k)
        .background(back)
        .cornerRadius(8)
        .frame(maxWidth: cardWidth)
    }

    func preview(_ item: Item) -> some View {
        let line: CGFloat = m.hover == item.id ? 4 : 0
        return Image(nsImage: item.image ?? m.icon)
            .resizable()
            .scaledToFit()
            .frame(width: cardWidth, height: cardWidth * 0.62)
            .padding(5)
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(Color.accentColor, lineWidth: line))
            .padding(11 * k)
            .overlay(closeButton(item), alignment: .topLeading)
    }

    @ViewBuilder
    func closeButton(_ item: Item) -> some View {
        if m.hover == item.id {
            Button(action: { m.overClose = false; remove(item) }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10 * k, weight: .bold))
                    .foregroundColor(m.overClose ? .white : Color.black.opacity(0.65))
                    .frame(width: 22 * k, height: 22 * k)
                    .background(Circle().fill(m.overClose ? Color.red : Color.white.opacity(0.92)))
                    .shadow(color: Color.black.opacity(0.35), radius: 3, y: 1)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { m.overClose = $0 }
        }
    }

    func card(_ i: Int, _ item: Item) -> some View {
        let big: CGFloat = m.hover == item.id ? 1.05 : 1
        let scale: CGFloat = m.shown ? big : 0.1
        let place: CGPoint = m.shown ? target(i) : m.origin
        let spring = Animation.spring(response: 0.38, dampingFraction: 0.75)
            .delay(Double(i) * 0.03)
        return VStack(spacing: 2 * k) {
            preview(item)
            label(i, item)
        }
        .contentShape(Rectangle())
        .onHover { inside in m.hover = inside ? item.id : nil }
        .onTapGesture { pick(item) }
        .scaleEffect(scale)
        .opacity(m.shown ? 1 : 0)
        .position(place)
        .animation(spring, value: m.shown)
        .animation(.easeOut(duration: 0.15), value: m.hover)
        .animation(spring, value: m.items.count)
    }
}

final class Panel: NSPanel {
    var onEsc: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEsc() }
}

final class App: NSObject, NSApplicationDelegate {
    let model = Model()
    var panel: Panel?
    var status: NSStatusItem?
    let settings = Settings()
    var window: NSWindow?
    var tap: CFMachPort?
    var isOpen = false
    var pickAction: ((Item) -> Void)?
    var current: pid_t = 0
    var generation = 0
    var saved: [(AXUIElement, AnyObject, AnyObject)] = []

    func applicationDidFinishLaunching(_ n: Notification) {
        holdDock(false)
        NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification,
            object: nil, queue: .main) { [weak self] note in
            if note.object as AnyObject === self?.window { self?.centerWindow() }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification,
            object: nil, queue: .main) { [weak self] note in
            if note.object as AnyObject === self?.window { self?.settings.stopRecording() }
        }
        settings.changed = { [weak self] in self?.applyMenuBar() }
        applyMenuBar()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification,
            object: nil, queue: .main) { [weak self] note in
            if note.object as AnyObject === self?.window {
                self?.settings.stopRecording()
                NSApp.setActivationPolicy(.accessory)
            }
        }
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if !atLogin { openSettings() }

        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        _ = CGRequestScreenCaptureAccess()

        startTap()
    }

    func applicationWillTerminate(_ n: Notification) { holdDock(false) }

    func applyMenuBar() {
        if let old = status { NSStatusBar.system.removeStatusItem(old); status = nil }
        guard settings.showIcon else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: settings.icon, accessibilityDescription: "PeekDock")
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Quit PeekDock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        status = item
    }

    @objc func openSettings() {
        if window == nil { window = settingsWindow(settings) }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { self.centerWindow() }
    }

    func centerWindow() {
        guard let w = window, let area = (w.screen ?? NSScreen.main)?.visibleFrame else { return }
        w.setFrameOrigin(NSPoint(x: area.midX - w.frame.width / 2, y: area.midY - w.frame.height / 2))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return true
    }

    func startTap() {
        let callback: CGEventTapCallBack = { _, type, event, ref in
            let me = Unmanaged<App>.fromOpaque(ref!).takeUnretainedValue()
            return me.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
            callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let port = tap else {
            // No permission yet: try again shortly
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.startTap() }
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    // Returns true when the key press is used up by PeekDock
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port = tap { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        }
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        guard type == .keyDown, !settings.recording else { return false }
        let mods = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        if isOpen && key == 53 && mods.isEmpty {   // Esc always closes
            close()
            return true
        }
        guard Int(key) == settings.keyCode && mods.rawValue == settings.mods else {
            return isOpen && mods.isEmpty && navigate(Int(key))
        }
        if isOpen { close(); return true }
        return openUnderMouse()
    }

    // Arrows or 1-9 choose a window, Return opens it
    func navigate(_ key: Int) -> Bool {
        let items = model.items
        let n = items.count
        guard n > 0 else { return false }
        let current = items.firstIndex { $0.id == model.hover }

        if key == 36 || key == 76 {
            if let c = current { pickAction?(items[c]) }
            return true
        }
        let numbers = [18, 19, 20, 21, 23, 22, 26, 28, 25]
        if let number = numbers.firstIndex(of: key) {
            if number < n { model.hover = items[number].id }
            return true
        }
        guard (123...126).contains(key) else { return false }
        guard let c = current else { model.hover = items[0].id; return true }

        var next = c
        if key == 123 { next = (c + n - 1) % n }
        if key == 124 { next = (c + 1) % n }
        if key == 125 || key == 126 {
            let cols = Int(ceil(Double(n).squareRoot()))
            let rows = (n + cols - 1) / cols
            let first = n - (rows - 1) * cols
            let row = c < first ? 0 : 1 + (c - first) / cols
            let pos = c < first ? c : (c - first) % cols
            let target = row + (key == 125 ? 1 : -1)
            if target >= 0 && target < rows {
                let count = row == 0 ? first : cols
                let newCount = target == 0 ? first : cols
                let shifted = Int((Double(pos) + Double(newCount - count) / 2).rounded())
                let newPos = min(max(shifted, 0), newCount - 1)
                next = target == 0 ? newPos : first + (target - 1) * cols + newPos
            }
        }
        model.hover = items[next].id
        return true
    }

    // The x on a card: press the window's own close button
    func closeWindow(_ item: Item, _ app: NSRunningApplication) {
        guard let value = attr(item.ax, "AXCloseButton") else { return }
        AXUIElementPerformAction(value as! AXUIElement, "AXPress" as CFString)
        let mine = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard mine == self.generation else { return }
            let windows = attr(AXUIElementCreateApplication(app.processIdentifier), "AXWindows") as? [AXUIElement] ?? []
            if windows.contains(where: { CFEqual($0, item.ax) }) {
                // Still open, probably asking to save: show it to the person
                self.pickAction?(item)
                return
            }
            self.model.items.removeAll { $0.id == item.id }
            self.model.hover = nil
            if self.model.items.isEmpty { self.close() }
        }
    }

    func dockItem() -> (NSRunningApplication, CGRect, NSScreen)? {
        let mouse = NSEvent.mouseLocation
        let mainH = NSScreen.screens[0].frame.maxY
        var hit: AXUIElement?
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(),
            Float(mouse.x), Float(mainH - mouse.y), &hit)
        guard let el = hit, attr(el, "AXRole") as? String == "AXDockItem",
              let url = attr(el, "AXURL") as? URL,
              let app = NSWorkspace.shared.runningApplications.first(where: {
                  $0.bundleURL?.standardizedFileURL.path == url.standardizedFileURL.path }),
              let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) })
        else { return nil }
        var point = CGPoint(x: mouse.x, y: mainH - mouse.y)
        var size = CGSize.zero
        if let p = attr(el, "AXPosition"), let z = attr(el, "AXSize") {
            AXValueGetValue(p as! AXValue, .cgPoint, &point)
            AXValueGetValue(z as! AXValue, .cgSize, &size)
        }
        let icon = CGRect(x: point.x, y: mainH - point.y - size.height,
                          width: size.width, height: size.height)
        return (app, icon, screen)
    }

    func openUnderMouse() -> Bool {
        guard let hit = dockItem() else { return false }
        open(hit)
        return true
    }

    func open(_ hit: (NSRunningApplication, CGRect, NSScreen)) {
        generation += 1
        current = hit.0.processIdentifier
        let mine = generation
        Task { @MainActor in await show(hit.0, hit.1, hit.2, mine) }
    }

    @MainActor
    func show(_ app: NSRunningApplication, _ iconFrame: CGRect, _ screen: NSScreen, _ mine: Int) async {
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        let windows = attr(axApp, "AXWindows") as? [AXUIElement] ?? []
        var items: [Item] = []
        for ax in windows where attr(ax, "AXSubrole") as? String != "AXUnknown" {
            var wid: CGWindowID = 0
            guard axWindowID(ax, &wid) == .success else { continue }
            let title = attr(ax, "AXTitle") as? String ?? ""
            items.append(Item(id: Int(wid), title: title.isEmpty ? (app.localizedName ?? "Window") : title,
                              ax: ax, image: nil))
        }
        guard !items.isEmpty else { close(); return }

        // Room for the Dock at its zoomed size, plus its name bubble
        let dock = UserDefaults(suiteName: "com.apple.dock")
        var tile = CGFloat(dock?.double(forKey: "tilesize") ?? 64)
        if tile == 0 { tile = 64 }
        let side = dock?.string(forKey: "orientation") ?? "bottom"
        let clearance = side == "bottom" ? tile + 30 : 20

        // Take every picture first, so the previews open with real windows
        let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        let shots = items.map { item in
            Task { @MainActor () -> NSImage? in
                guard let sc = content?.windows.first(where: { Int($0.windowID) == item.id }) else { return nil }
                let cfg = SCStreamConfiguration()
                cfg.width = max(Int(sc.frame.width), 1)
                cfg.height = max(Int(sc.frame.height), 1)
                cfg.showsCursor = false
                guard let cg = try? await SCScreenshotManager.captureImage(
                    contentFilter: SCContentFilter(desktopIndependentWindow: sc), configuration: cfg)
                else { return nil }
                return NSImage(cgImage: cg, size: .zero)
            }
        }
        for (i, shot) in shots.enumerated() { items[i].image = await shot.value }
        guard mine == generation else { return }

        panel?.orderOut(nil)
        model.shown = false
        model.hover = nil
        model.overClose = false
        model.items = items
        model.icon = app.icon ?? NSImage()
        model.size = screen.frame.size
        model.origin = CGPoint(x: iconFrame.midX - screen.frame.minX, y: screen.frame.maxY - iconFrame.midY)
        model.bottom = screen.frame.height - clearance

        if desktopIsClear() {
            // Remember each window's real place and size before the Dock takes up room
            saved = items.compactMap { item in
                guard let pos = attr(item.ax, "AXPosition"), let size = attr(item.ax, "AXSize")
                else { return nil }
                return (item.ax, pos, size)
            }
            holdDock(true)
        }
        let p = Panel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                      backing: .buffered, defer: false)
        p.level = .popUpMenu
        p.isOpaque = false
        p.backgroundColor = .clear
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.onEsc = { [weak self] in self?.close() }
        let pick: (Item) -> Void = { [weak self] item in
                // Hide the Dock again first, then open the window
                let wait = UserDefaults.standard.bool(forKey: "restoreAutoHide") ? 0.35 : 0
                self?.close()
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                    AXUIElementSetAttributeValue(item.ax, "AXMinimized" as CFString, kCFBooleanFalse)
                    app.activate()
                    AXUIElementPerformAction(item.ax, "AXRaise" as CFString)
                }
            }
        pickAction = pick
        p.contentView = NSHostingView(rootView: Overlay(m: model,
            pick: pick,
            close: { [weak self] in self?.close() },
            remove: { [weak self] item in self?.closeWindow(item, app) }))
        p.makeKeyAndOrderFront(nil)
        panel = p
        isOpen = true
        p.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            if mine == self.generation { self.model.shown = true }
        }

    }

    func close() {
        isOpen = false
        generation += 1
        holdDock(false)
        let frames = saved
        saved = []
        if !frames.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                for (window, pos, size) in frames {
                    AXUIElementSetAttributeValue(window, "AXPosition" as CFString, pos)
                    AXUIElementSetAttributeValue(window, "AXSize" as CFString, size)
                }
            }
        }
        model.shown = false
        let old = panel
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { old?.orderOut(nil) }
    }
}

let application = NSApplication.shared
let delegate = App()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
