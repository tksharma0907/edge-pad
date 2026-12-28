// Settings window, laid out like System Settings.
import SwiftUI
import Combine

enum Settings {
    static let d = UserDefaults.standard
    static var enabled: Bool { d.object(forKey: "enabled") as? Bool ?? true }
    static var edgeWidth: Float { Float(d.object(forKey: "edgeWidth") as? Double ?? 0.12) }
    static var sensitivity: Float { Float(d.object(forKey: "sensitivity") as? Double ?? 1.3) }
}

extension ButtonAction {
    var symbol: String {
        switch self {
        case .previous: return "backward.fill"
        case .playPause:
            guard let playing = NowPlaying.shared.playing else { return "playpause.fill" }
            return playing ? "pause.fill" : "play.fill"
        case .next: return "forward.fill"
        case .mute: return "speaker.slash.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .screenshot: return "camera.viewfinder"
        case .keystroke: return "keyboard"
        case .appleShortcut: return "square.stack.3d.up.fill"
        }
    }
}

enum Page: String, CaseIterable, Identifiable {
    case controls = "Controls", gestures = "Gestures", sliders = "Sliders", haptics = "Haptics"
    case general = "General", permissions = "Permissions", troubleshooting = "Troubleshooting"
    var id: String { rawValue }
    var icon: (String, Color) {
        switch self {
        case .controls: return ("hand.tap.fill", .blue)
        case .gestures: return ("scribble.variable", .purple)
        case .sliders: return ("slider.vertical.3", .orange)
        case .haptics: return ("waveform", .pink)
        case .general: return ("gearshape.fill", .gray)
        case .permissions: return ("hand.raised.fill", .indigo)
        case .troubleshooting: return ("stethoscope", .green)
        }
    }
}

struct SettingsView: View {
    @State private var page: Page? = .controls
    @State private var trusted = AXIsProcessTrusted()
    @State private var recording = CGPreflightScreenCaptureAccess()
    @AppStorage("buttonsOn") private var buttonsOn = true
    @AppStorage("buttonCount") private var count = 3
    private let tick = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    // Screen Recording only matters once a button takes screenshots.
    private var missing: Int {
        let needsRecording = (buttonsOn && (0..<count).contains { Buttons.action($0) == .screenshot })
            || (Gestures.enabled && Shape.allCases.contains { Gestures.action($0) == .copyText })
        return (trusted ? 0 : 1) + (needsRecording && !recording ? 1 : 0)
    }

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { p in
                Label {
                    Text(p.rawValue)
                } icon: {
                    Image(systemName: p.icon.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(p.icon.1.gradient, in: .rect(cornerRadius: 6))
                }
                .badge(p == .permissions ? missing : 0)
                .tag(p)
            }
            .navigationSplitViewColumnWidth(200)
        } detail: {
            Group {
                switch page ?? .controls {
                case .controls: ControlsPage()
                case .gestures: GesturesPage()
                case .sliders: SlidersPage()
                case .haptics: HapticsPage()
                case .general: GeneralPage()
                case .permissions: PermissionsPage(trusted: trusted, recording: recording)
                case .troubleshooting: TroubleshootingPage()
                }
            }
            .navigationTitle((page ?? .controls).rawValue)
        }
        .frame(width: 760, height: 540)
        .onReceive(tick) { _ in
            trusted = AXIsProcessTrusted()
            recording = CGPreflightScreenCaptureAccess()
        }
    }
}

// MARK: - Controls: the trackpad itself is the editor
struct ControlsPage: View {
    @AppStorage("enabled") private var enabled = true
    @AppStorage("edgeWidth") private var edgeWidth = 0.12
    @AppStorage("buttonsOn") private var buttonsOn = true
    @AppStorage("buttonCount") private var count = 3
    @AppStorage("rowHeight") private var rowHeight = 0.22
    @AppStorage("bottomAction") private var bottom = BottomAction.scrub.rawValue
    @AppStorage("bottomHeight") private var bottomHeight = 0.12
    @ObservedObject private var live = Monitor.shared
    @ObservedObject private var media = NowPlaying.shared
    @State private var editing: Int?
    @State private var redraw = 0   // bumps when a button changes
    private let padWidth: CGFloat = 440, padHeight: CGFloat = 250

    var body: some View {
        Form {
            Section {
                pad.frame(maxWidth: .infinity)
            } footer: {
                HStack {
                    Text("Hold ⌘, then tap a button or slide an edge. Click a button to change it.")
                    Spacer()
                    if let playing = media.playing {
                        Label(playing ? "Playing" : "Paused", systemImage: playing ? "waveform" : "pause.circle")
                            .symbolEffect(.variableColor.iterative, isActive: playing)
                    }
                }
                .font(.callout).foregroundStyle(.secondary)
            }
            Section("Top buttons") {
                Toggle("Show button row", isOn: $buttonsOn)
                Stepper(value: $count, in: 1...8) { LabeledContent("Number of buttons", value: "\(count)") }
                    .disabled(!buttonsOn)
                LabeledContent("Row height") {
                    Slider(value: $rowHeight, in: 0.14...0.4).frame(width: 200)
                }
                .disabled(!buttonsOn)
                Button("Reset button sizes") {
                    rowHeight = 0.22
                    for i in 0..<8 { Settings.d.removeObject(forKey: "weight\(i)") }
                    redraw += 1
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { media.refresh() }
    }

    private var pad: some View {
        let side = CGFloat(edgeWidth) * padWidth
        return VStack(spacing: 8) {
            if buttonsOn {
                GeometryReader { geo in
                    let _ = redraw
                    let free = geo.size.width - CGFloat(count - 1) * 5
                    HStack(spacing: 5) {
                        ForEach(0..<count, id: \.self) { i in
                            tile(i).frame(width: free * Buttons.weight(i) / Buttons.totalWeight)
                        }
                    }
                }
                .frame(height: CGFloat(rowHeight) * (padHeight - 20))
            }
            HStack(spacing: 8) {
                strip(symbol: "sun.max.fill", color: .orange, width: side)
                VStack(spacing: 8) {
                    Image(systemName: live.flash?.symbol ?? "command").font(.system(size: 30, weight: .light))
                    Text(live.flash?.title ?? "Trackpad").font(.callout)
                }
                .foregroundStyle(live.flash == nil ? .tertiary : .primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                strip(symbol: "speaker.wave.2.fill", color: .blue, width: side)
            }
            if bottom != BottomAction.off.rawValue {
                Image(systemName: bottom == BottomAction.apps.rawValue ? "square.on.square" : "arrow.left.and.right")
                    .font(.caption)
                    .frame(maxWidth: .infinity)
                    .frame(height: CGFloat(bottomHeight) * (padHeight - 20))
                    .background(.green.opacity(0.25), in: .capsule)
                    .padding(.horizontal, side + 8)
            }
        }
        .padding(10)
        .frame(width: padWidth, height: padHeight)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 22))
        .overlay { FingerDot() }
        .opacity(enabled ? 1 : 0.4)
    }

    private func strip(symbol: String, color: Color, width: CGFloat) -> some View {
        Image(systemName: symbol)
            .frame(width: width)
            .frame(maxHeight: .infinity)
            .background(color.opacity(0.25), in: .capsule)
    }

    private func tile(_ i: Int) -> some View {
        let _ = redraw
        return Button { editing = i } label: {
            VStack(spacing: 4) {
                Image(systemName: Buttons.action(i).symbol).font(.system(size: 16))
                if count <= 4 && rowHeight >= 0.2 { Text(Buttons.label(i)).font(.caption2).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(editing == i ? AnyShapeStyle(.tint.opacity(0.5)) : AnyShapeStyle(.primary.opacity(0.1)),
                        in: .rect(cornerRadius: 11))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Buttons.label(i))
        .popover(isPresented: Binding(get: { editing == i }, set: { if !$0 && editing == i { editing = nil } }),
                 arrowEdge: .bottom) { editor(i) }
    }

    private func editor(_ i: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Button \(i + 1)").font(.headline)
            Picker("Action", selection: Binding(
                get: { let _ = redraw; return Buttons.action(i).rawValue },
                set: { Settings.d.set($0, forKey: "button\(i)"); redraw += 1 })) {
                ForEach(ButtonAction.allCases) { Label($0.title, systemImage: $0.symbol).tag($0.rawValue) }
            }
            if Buttons.action(i) == .keystroke { KeyRecorder(index: i) { redraw += 1 } }
            if Buttons.action(i) == .appleShortcut { ShortcutPicker(index: i) { redraw += 1 } }
            LabeledContent("Width") {
                Slider(value: Binding(
                    get: { let _ = redraw; return Buttons.weight(i) },
                    set: { Settings.d.set(($0 * 10).rounded() / 10, forKey: "weight\(i)"); redraw += 1 }), in: 0.5...3)
            }
            .disabled(count == 1)
            Button("Try it") { Buttons.action(i).run(i) }
        }
        .padding(16)
        .frame(width: 290)
    }
}

// MARK: - Other pages
struct SlidersPage: View {
    @AppStorage("edgeWidth") private var edgeWidth = 0.12
    @AppStorage("sensitivity") private var sensitivity = 1.3
    @AppStorage("bottomAction") private var bottom = BottomAction.scrub.rawValue
    @AppStorage("bottomHeight") private var bottomHeight = 0.12

    var body: some View {
        Form {
            Section("Edges") {
                LabeledContent("Left edge", value: "Brightness")
                LabeledContent("Right edge", value: "Volume")
                Picker("Bottom edge", selection: $bottom) {
                    ForEach(BottomAction.allCases) { Text($0.title).tag($0.rawValue) }
                }
            }
            Section {
                LabeledContent("Side bar width  \(Int((edgeWidth * 100).rounded()))%") {
                    Slider(value: $edgeWidth, in: 0.06...0.25).frame(width: 220)
                }
                LabeledContent("Bottom bar height  \(Int((bottomHeight * 100).rounded()))%") {
                    Slider(value: $bottomHeight, in: 0.08...0.2).frame(width: 220)
                }
                .disabled(bottom == BottomAction.off.rawValue)
                LabeledContent("Sensitivity  \(String(format: "%.1f", sensitivity))×") {
                    Slider(value: $sensitivity, in: 0.6...2.5).frame(width: 220)
                }
            } footer: {
                Text("Higher sensitivity means less finger travel for each step.").foregroundStyle(.secondary)
            }
            Button("Reset sliders") { edgeWidth = 0.12; sensitivity = 1.3; bottomHeight = 0.12 }
        }
        .formStyle(.grouped)
    }
}

struct HapticsPage: View {
    @AppStorage("haptics") private var haptics = true
    @AppStorage("hapticStrength") private var strength = 4

    var body: some View {
        Form {
            Section {
                Toggle("Haptic ticks", isOn: $haptics)
                Picker("Strength", selection: $strength) {
                    Text("Light").tag(3)
                    Text("Medium").tag(4)
                    Text("Strong").tag(6)
                }
                .pickerStyle(.segmented)
                .disabled(!haptics)
                .onChange(of: strength) { Haptics.tick() }
            } footer: {
                Text("A tick for each slider step and button tap. Rest a finger on the trackpad to feel a change.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct GeneralPage: View {
    @AppStorage("enabled") private var enabled = true

    var body: some View {
        Form {
            Section {
                Toggle("Enable EdgePad", isOn: $enabled)
                LoginToggle()
            }
        }
        .formStyle(.grouped)
    }
}

struct PermissionsPage: View {
    let trusted: Bool, recording: Bool

    var body: some View {
        Form {
            Section {
                row("Accessibility", "Needed to notice ⌘ and hold the pointer still.", trusted, "Privacy_Accessibility")
                row("Screen Recording", "Needed for screenshots and copying text from the screen.", recording, "Privacy_ScreenCapture")
            } footer: {
                Text("After EdgePad is rebuilt, macOS may ask for these again.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ name: String, _ why: String, _ granted: Bool, _ pane: String) -> some View {
        LabeledContent {
            if granted {
                Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Allow…") {
                    if pane == "Privacy_ScreenCapture" { CGRequestScreenCaptureAccess() }
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
                }
            }
        } label: {
            Text(name)
            Text(why)
        }
    }
}

struct TroubleshootingPage: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Hold ⌘ and touch the trackpad to see what EdgePad detects.").foregroundStyle(.secondary)
                MonitorCard()
            }
            .padding(20)
        }
    }
}

final class SettingsWindow {
    private var window: NSWindow?
    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView())
            host.sceneBridgingOptions = [.title, .toolbars]   // page name in the title bar
            let w = NSWindow(contentViewController: host)
            w.title = Page.controls.rawValue
            w.identifier = NSUserInterfaceItemIdentifier("settings")
            w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            w.toolbarStyle = .unified
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            Monitor.shared.log("window title: \(self?.window?.title ?? "none")")
        }
    }
}
