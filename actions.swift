// What a gesture can do.
import AppKit
import CoreAudio
import Vision

enum GestureAction: String, CaseIterable, Identifiable {
    case copyText, micMute, keepAwake, latestDownload, workSetup, keystroke, appleShortcut, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .copyText: return "Copy text from screen"
        case .micMute: return "Mic mute"
        case .keepAwake: return "Keep awake"
        case .latestDownload: return "Open latest download"
        case .workSetup: return "Work setup"
        case .keystroke: return "Keyboard shortcut"
        case .appleShortcut: return "Apple Shortcut"
        case .off: return "Off"
        }
    }

    func run(_ shape: Shape) {
        switch self {
        case .copyText: CopyText.run()
        case .micMute: Mic.toggle()
        case .keepAwake: KeepAwake.toggle()
        case .latestDownload: openLatestDownload()
        case .workSetup: WorkSetup.open()
        case .keystroke:
            if let combo = KeyCombo.load(Gestures.slot(shape)) {
                combo.send()
                Toast.shared.show("keyboard", combo.label)
            } else { Toast.shared.show("keyboard", "Record keys in Settings") }
        case .appleShortcut:
            let name = AppleShortcuts.name(Gestures.slot(shape))
            if !name.isEmpty { AppleShortcuts.run(name) }
            Toast.shared.show("square.stack.3d.up.fill", name.isEmpty ? "Choose a shortcut in Settings" : name)
        case .off: break
        }
    }
}

enum CopyText {
    private static var running = false
    static func run() {
        guard !running else { return }
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            Toast.shared.show("exclamationmark.triangle.fill", "Allow Screen Recording for EdgePad")
            return
        }
        running = true
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("edgepad-ocr.png")
        try? FileManager.default.removeItem(at: url)
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-i", "-x", url.path]
        task.terminationHandler = { _ in
            var text: String?
            if FileManager.default.fileExists(atPath: url.path) {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                try? VNImageRequestHandler(url: url).perform([request])
                text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                try? FileManager.default.removeItem(at: url)
            }
            DispatchQueue.main.async {
                running = false
                guard let text else { return }   // cancelled
                if text.isEmpty { Toast.shared.show("text.viewfinder", "No text found"); return }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                Toast.shared.show("doc.on.clipboard.fill", "Text copied")
            }
        }
        do { try task.run() } catch { running = false }
    }
}

// Mutes the default input, using its mute switch or else its input level.
enum Mic {
    private static func device() -> AudioDeviceID {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return id
    }
    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain)
    }
    static var isMuted: Bool {
        let id = device()
        var mute = address(kAudioDevicePropertyMute)
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectGetPropertyData(id, &mute, 0, nil, &size, &muted) == noErr, muted == 1 { return true }
        var level = address(0x766D7663)
        var value: Float32 = 1
        var levelSize = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(id, &level, 0, nil, &levelSize, &value) == noErr && value <= 0.001
    }
    static func toggle() {
        defer { Indicators.shared.refresh() }
        let id = device()
        var mute = address(kAudioDevicePropertyMute)
        var settable: DarwinBoolean = false
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        if AudioObjectIsPropertySettable(id, &mute, &settable) == noErr, settable.boolValue,
           AudioObjectGetPropertyData(id, &mute, 0, nil, &size, &muted) == noErr {
            var next: UInt32 = muted == 0 ? 1 : 0
            if AudioObjectSetPropertyData(id, &mute, 0, nil, size, &next) == noErr { report(next == 1); return }
        }
        var level = address(0x766D7663)   // 'vmvc'
        var value: Float32 = 0
        var levelSize = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(id, &level, 0, nil, &levelSize, &value) == noErr else {
            Toast.shared.show("mic.badge.xmark", "This mic can't be muted")
            return
        }
        let muting = value > 0.001
        if muting { Settings.d.set(value, forKey: "micLevel") }
        var next: Float32 = muting ? 0 : max(0.1, Settings.d.object(forKey: "micLevel") as? Float ?? 0.75)
        guard AudioObjectSetPropertyData(id, &level, 0, nil, levelSize, &next) == noErr else {
            Toast.shared.show("mic.badge.xmark", "This mic can't be muted")
            return
        }
        report(muting)
    }
    private static func report(_ muted: Bool) {
        Toast.shared.show(muted ? "mic.slash.fill" : "mic.fill", muted ? "Mic muted" : "Mic on")
    }
}

enum KeepAwake {
    private static var process: Process?
    static var isOn: Bool { process?.isRunning == true }
    static func toggle() {
        defer { Indicators.shared.refresh() }
        if let p = process, p.isRunning {
            p.terminate()
            process = nil
            Toast.shared.show("moon.zzz.fill", "Keep awake off")
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        // -w ends it if EdgePad quits.
        p.arguments = ["-d", "-i", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        guard (try? p.run()) != nil else { return }
        process = p
        Toast.shared.show("cup.and.saucer.fill", "Keep awake on")
    }
}

func openLatestDownload() {
    let fm = FileManager.default
    let folder = fm.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    let items = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.addedToDirectoryDateKey],
        options: [.skipsHiddenFiles])) ?? []
    func added(_ u: URL) -> Date {
        (try? u.resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate) ?? .distantPast
    }
    let unfinished = ["crdownload", "download", "part"]
    guard let newest = items.filter({ !unfinished.contains($0.pathExtension) }).max(by: { added($0) < added($1) }) else {
        Toast.shared.show("tray", "No download to open")
        return
    }
    // Apps, installers and scripts are only shown in Finder, never run by a gesture.
    let runnable = ["app", "pkg", "mpkg", "dmg", "command", "sh", "tool", "terminal", "workflow", "scpt", "jar"]
    if runnable.contains(newest.pathExtension.lowercased()) || (fm.isExecutableFile(atPath: newest.path) && !newest.hasDirectoryPath) {
        NSWorkspace.shared.activateFileViewerSelecting([newest])
    } else {
        NSWorkspace.shared.open(newest)
    }
    Toast.shared.show("arrow.down.circle.fill", newest.lastPathComponent)
}

// Apps, folders and websites that open together.
enum WorkSetup {
    static var items: [String] {
        get { Settings.d.stringArray(forKey: "workItems") ?? [] }
        set { Settings.d.set(newValue, forKey: "workItems") }
    }
    static func url(_ item: String) -> URL? {
        item.hasPrefix("/") ? URL(fileURLWithPath: item) : URL(string: item)
    }
    static func open() {
        guard !items.isEmpty else { Toast.shared.show("briefcase", "Add apps in Settings → Gestures"); return }
        for item in items { if let u = url(item) { NSWorkspace.shared.open(u) } }
        Toast.shared.show("briefcase.fill", "Opening work setup")
    }
}
