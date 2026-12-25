import Cocoa
import SwiftUI
import ServiceManagement

let menuIcons = ["rectangle.3.group", "macwindow.on.rectangle", "dock.rectangle",
                 "square.grid.2x2"]
let repo = "https://github.com/thabet1thabet1/PeekDock"

final class Settings: ObservableObject {
    var changed: () -> Void = {}
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var showIcon = UserDefaults.standard.object(forKey: "showIcon") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showIcon, forKey: "showIcon"); changed() }
    }
    @Published var icon = menuIcons.first { $0 == UserDefaults.standard.string(forKey: "icon") } ?? menuIcons[0] {
        didSet { UserDefaults.standard.set(icon, forKey: "icon"); changed() }
    }

    @Published var keyCode = UserDefaults.standard.object(forKey: "keyCode") as? Int ?? 49
    @Published var mods = UInt64(UserDefaults.standard.integer(forKey: "mods"))
    @Published var keyName = UserDefaults.standard.string(forKey: "keyName") ?? "Space"
    @Published var recording = false
    var recorder: Any?

    func setShortcut(_ code: Int, _ flags: UInt64, _ name: String) {
        keyCode = code; mods = flags; keyName = name
        let d = UserDefaults.standard
        d.set(code, forKey: "keyCode"); d.set(Int(flags), forKey: "mods"); d.set(name, forKey: "keyName")
    }

    func stopRecording() {
        if let r = recorder { NSEvent.removeMonitor(r); recorder = nil }
        recording = false
    }

    func record() {
        stopRecording()
        recording = true
        recorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self = self else { return e }
            if e.keyCode != 53 {   // Esc cancels
                var name = ""
                let flags = e.modifierFlags.intersection([.command, .control, .option, .shift])
                if flags.contains(.control) { name += "⌃" }
                if flags.contains(.option) { name += "⌥" }
                if flags.contains(.shift) { name += "⇧" }
                if flags.contains(.command) { name += "⌘" }
                let special: [UInt16: String] = [49: "Space", 36: "Return", 48: "Tab", 51: "Delete",
                    123: "←", 124: "→", 125: "↓", 126: "↑"]
                let typed = (e.charactersIgnoringModifiers ?? "").uppercased()
                let printable = typed.unicodeScalars.first.map { $0.value > 32 && $0.value < 0xF700 } ?? false
                name += special[e.keyCode] ?? (printable ? typed : "Key \(e.keyCode)")
                self.setShortcut(Int(e.keyCode), UInt64(flags.rawValue), name)
            }
            self.stopRecording()
            return nil
        }
    }

    func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            NSAlert(error: error).runModal()
        }
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        login = SMAppService.mainApp.status == .enabled
    }
}

struct General: View {
    @ObservedObject var s: Settings

    func row<V: View>(_ name: String, _ view: V) -> some View {
        HStack(spacing: 10) {
            Text(name).frame(width: 130, alignment: .trailing)
            view.frame(width: 180, alignment: .leading)
        }
    }

    func choice(_ name: String) -> some View {
        let on = s.icon == name
        return VStack(spacing: 10) {
            Image(systemName: name)
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 44, height: 40)
                .overlay(Rectangle().stroke(Color.accentColor, lineWidth: on ? 2 : 0))
            Circle().fill(on ? Color.accentColor : Color.gray).frame(width: 8, height: 8)
        }
        .contentShape(Rectangle())
        .onTapGesture { s.icon = name }
    }

    var body: some View {
        VStack(spacing: 14) {
            row("Startup:", Toggle("Start at Login",
                isOn: Binding(get: { s.login }, set: { s.setLogin($0) })))
            row("Menu Bar:", Toggle("Show Icon", isOn: $s.showIcon))
            HStack(spacing: 20) {
                ForEach(menuIcons, id: \.self) { choice($0) }
            }
            .padding(.top, 12)
            Text("If the icon is hidden, open PeekDock again to get this window.")
                .font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
        .frame(width: 560)
    }
}

struct Shortcuts: View {
    @ObservedObject var s: Settings

    func pill(_ text: String) -> some View {
        Text(text)
            .frame(width: 150)
            .padding(.vertical, 5)
            .background(Capsule().stroke(Color.gray.opacity(0.3)))
    }

    func row<V: View>(_ name: String, _ view: V) -> some View {
        HStack { Text(name); Spacer(); view }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Peek at Windows").bold()
            row("Hover a Dock icon, then press:", Button(action: { s.record() }) {
                pill(s.recording ? "Press a key…" : s.keyName)
                    .contentShape(Capsule())
            }.buttonStyle(.plain))
            HStack {
                Text("Click the box to change it.")
                    .font(.footnote).foregroundColor(.secondary)
                Spacer()
                Button("Reset") { s.stopRecording(); s.setShortcut(49, 0, "Space") }
            }
            Divider()
            Text("While Windows Are Showing").bold()
            row("Open a window:", pill("Click or Return"))
            row("Choose a window:", pill("Arrows or 1–9"))
            row("Close the previews:", pill("\(s.keyName) or Esc"))
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
        .frame(width: 560)
        .onDisappear { s.stopRecording() }
    }
}

struct About: View {
    func link(_ title: String, _ address: String) -> some View {
        Button(title) {
            if let url = URL(string: address) { NSWorkspace.shared.open(url) }
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 20) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    Text("PeekDock").font(.title2).bold()
                    Text("Version 1.0.0")
                    Text("See an app's windows right from the Dock.").foregroundColor(.secondary)
                }
            }
            Divider()
            HStack {
                Spacer()
                link("View on GitHub", repo)
                link("Contact Us", "mailto:peekdock@gmail.com")
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 22)
        .frame(width: 560)
    }
}

func settingsWindow(_ s: Settings) -> NSWindow {
    let tabs = NSTabViewController()
    tabs.tabStyle = .toolbar
    func add<V: View>(_ title: String, _ symbol: String, _ view: V) {
        let page = NSHostingController(rootView: view)
        page.title = title
        page.sizingOptions = [.preferredContentSize]
        let item = NSTabViewItem(viewController: page)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        tabs.addTabViewItem(item)
    }
    add("General", "gearshape", General(s: s))
    add("Shortcuts", "command", Shortcuts(s: s))
    add("About", "info", About())
    let window = NSWindow(contentViewController: tabs)
    window.styleMask = [.titled, .closable]
    window.toolbarStyle = .preference
    window.isReleasedWhenClosed = false
    window.center()
    return window
}
