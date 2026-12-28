// Button actions that send a keyboard shortcut or run an Apple Shortcut.
import AppKit
import SwiftUI

struct KeyCombo {
    let code: UInt16, flags: UInt64, label: String

    static func load(_ i: Int) -> KeyCombo? {
        guard let d = Settings.d.dictionary(forKey: "key\(i)"), let code = d["code"] as? Int,
              let flags = d["flags"] as? Int, let label = d["label"] as? String else { return nil }
        return KeyCombo(code: UInt16(code), flags: UInt64(flags), label: label)
    }
    func save(_ i: Int) {
        Settings.d.set(["code": Int(code), "flags": Int(flags), "label": label], forKey: "key\(i)")
    }

    init(code: UInt16, flags: UInt64, label: String) { self.code = code; self.flags = flags; self.label = label }

    init(_ e: NSEvent) {
        var flags = CGEventFlags(), text = ""
        let m = e.modifierFlags
        if m.contains(.control) { flags.insert(.maskControl); text += "⌃" }
        if m.contains(.option) { flags.insert(.maskAlternate); text += "⌥" }
        if m.contains(.shift) { flags.insert(.maskShift); text += "⇧" }
        if m.contains(.command) { flags.insert(.maskCommand); text += "⌘" }
        let named: [UInt16: String] = [36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        text += named[e.keyCode] ?? (e.charactersIgnoringModifiers ?? "?").uppercased()
        self.init(code: e.keyCode, flags: flags.rawValue, label: text)
    }

    func send() {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
            event?.flags = CGEventFlags(rawValue: flags)   // only the recorded modifiers
            event?.post(tap: .cghidEventTap)
        }
    }
}

enum AppleShortcuts {
    static func name(_ i: Int) -> String { Settings.d.string(forKey: "shortcut\(i)") ?? "" }

    private static func launch(_ args: [String], output: Pipe? = nil) -> Process? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        task.arguments = args
        if let output { task.standardOutput = output }
        return (try? task.run()) == nil ? nil : task
    }
    static func list(_ done: @escaping ([String]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let pipe = Pipe()
            var names: [String] = []
            if launch(["list"], output: pipe) != nil {
                names = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .split(separator: "\n").map(String.init).sorted()
            }
            DispatchQueue.main.async { done(names) }
        }
    }
    static func run(_ name: String) { _ = launch(["run", name]) }
}

// The extra controls in a button's popover.
struct KeyRecorder: View {
    let index: Int
    let changed: () -> Void
    @State private var monitor: Any?
    @State private var label = ""

    var body: some View {
        LabeledContent("Keys") {
            Button(monitor != nil ? "Press keys… (Esc cancels)" : label.isEmpty ? "Record" : label) {
                monitor == nil ? start() : stop()
            }
        }
        .onAppear { label = KeyCombo.load(index)?.label ?? "" }
        .onDisappear { stop() }
    }
    private func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            let plainEscape = e.keyCode == 53 && e.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            if !plainEscape {
                let combo = KeyCombo(e)
                combo.save(index)
                label = combo.label
                changed()
            }
            stop()
            return nil   // the keys are recorded, not acted on
        }
    }
    private func stop() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
    }
}

struct ShortcutPicker: View {
    let index: Int
    let changed: () -> Void
    @State private var names: [String] = []
    @State private var choice = ""

    var body: some View {
        Picker("Shortcut", selection: $choice) {
            Text("Choose…").tag("")
            ForEach(names, id: \.self) { Text($0).tag($0) }
        }
        .onAppear {
            choice = AppleShortcuts.name(index)
            names = choice.isEmpty ? [] : [choice]
            AppleShortcuts.list { names = $0 }
        }
        .onChange(of: choice) { Settings.d.set(choice, forKey: "shortcut\(index)"); changed() }
    }
}
