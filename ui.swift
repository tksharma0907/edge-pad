// Settings and the control center window.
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
        case .playPause: return "playpause.fill"
        case .next: return "forward.fill"
        case .mute: return "speaker.slash.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        }
    }
}

enum Zone: Equatable { case brightness, volume, button(Int) }

struct SettingsView: View {
    @AppStorage("enabled") var enabled = true
    @AppStorage("edgeWidth") var edgeWidth = 0.12
    @AppStorage("sensitivity") var sensitivity = 1.3
    @AppStorage("buttonsOn") var buttonsOn = true
    @AppStorage("buttonCount") var count = 3
    @State private var zone = Zone.button(0)
    @State private var trusted = AXIsProcessTrusted()
    @ObservedObject private var live = Monitor.shared
    @State private var redraw = 0   // bumps when a button's action changes
    private let tick = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
    private let padWidth: CGFloat = 440, padHeight: CGFloat = 280

    var body: some View {
        VStack(spacing: 14) {
            header
            HStack(alignment: .top, spacing: 14) {
                pad
                inspector
                    .padding(16)
                    .frame(width: 240, height: padHeight, alignment: .topLeading)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
            }
            footer
        }
        .padding(18)
        .padding(.top, 16)
        .opacity(1)
        .onReceive(tick) { _ in trusted = AXIsProcessTrusted() }
        .onChange(of: count) { if case .button(let i) = zone, i >= count { zone = .button(count - 1) } }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 40, height: 40)
            VStack(alignment: .leading) {
                Text("EdgePad").font(.title2.weight(.semibold))
                Text("Your trackpad, with shortcuts").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Enabled", isOn: $enabled).toggleStyle(.switch).labelsHidden()
        }
    }

    private var pad: some View {
        let strip = CGFloat(edgeWidth) * padWidth
        return VStack(spacing: 8) {
            if buttonsOn {
                HStack(spacing: 5) {
                    ForEach(0..<count, id: \.self) { i in buttonTile(i) }
                }
                .frame(height: 56)
            }
            HStack(spacing: 8) {
                slider(.brightness, "sun.max.fill", .orange, width: strip)
                VStack(spacing: 10) {
                    Image(systemName: live.flash?.symbol ?? "command")
                        .font(.system(size: 34, weight: .light))
                        .contentTransition(.symbolEffect(.replace))
                    Text(live.flash?.title ?? "Hold ⌘, then tap or slide")
                        .font(.callout)
                }
                .foregroundStyle(live.flash == nil ? .secondary : .primary)
                .animation(.snappy, value: live.flash?.title)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                slider(.volume, "speaker.wave.2.fill", .blue, width: strip)
            }
        }
        .padding(10)
        .frame(width: padWidth, height: padHeight)
        .overlay { FingerDot() }
        .glassEffect(.clear, in: .rect(cornerRadius: 24))
        .opacity(enabled ? 1 : 0.4)
    }

    private func slider(_ target: Zone, _ symbol: String, _ color: Color, width: CGFloat) -> some View {
        Button { zone = target } label: {
            VStack {
                Image(systemName: "chevron.up").font(.caption2)
                Spacer()
                Image(systemName: symbol)
                Spacer()
                Image(systemName: "chevron.down").font(.caption2)
            }
            .padding(.vertical, 12)
            .frame(width: width)
            .background(color.opacity(zone == target ? 0.5 : 0.2), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }

    private func buttonTile(_ i: Int) -> some View {
        let _ = redraw
        let selected = zone == .button(i)
        return Button { zone = .button(i) } label: {
            VStack(spacing: 5) {
                Image(systemName: Buttons.action(i).symbol).font(.system(size: 17))
                if count <= 4 { Text(Buttons.action(i).title).font(.caption2).lineLimit(1) }
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(selected ? AnyShapeStyle(.tint.opacity(0.55)) : AnyShapeStyle(.primary.opacity(0.1)),
                            in: .rect(cornerRadius: 12))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Buttons.action(i).title)
    }

    @ViewBuilder private var inspector: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch zone {
            case .brightness, .volume:
                Text(zone == .volume ? "Right edge: Volume" : "Left edge: Brightness").font(.headline)
                Text("Slide up or down.").foregroundStyle(.secondary)
                Text("Edge width  \(Int((edgeWidth * 100).rounded()))%")
                Slider(value: $edgeWidth, in: 0.06...0.25)
                Text("Sensitivity  \(String(format: "%.1f", sensitivity))×")
                Slider(value: $sensitivity, in: 0.6...2.5)
            case .button(let i):
                Text("Top button \(i + 1)").font(.headline)
                Picker("Action", selection: Binding(
                    get: { let _ = redraw; return Buttons.action(i).rawValue },
                    set: { Settings.d.set($0, forKey: "button\(i)"); redraw += 1 })) {
                    ForEach(ButtonAction.allCases) { Label($0.title, systemImage: $0.symbol).tag($0.rawValue) }
                }
                .labelsHidden()
                Button("Try it") { pressMediaKey(Buttons.action(i).mediaKey) }
                Divider()
                Stepper("Buttons in row: \(count)", value: $count, in: 1...8)
                Toggle("Show button row", isOn: $buttonsOn)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Circle().fill(!trusted ? .orange : enabled ? .green : .gray).frame(width: 8, height: 8)
            Text(!trusted ? "EdgePad needs permission to work" : enabled ? "Ready" : "Paused")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            if !buttonsOn {
                Button("Show top buttons") { buttonsOn = true; zone = .button(0) }.buttonStyle(.glass)
            }
            if !trusted {
                Button("Allow Access…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
                .buttonStyle(.glassProminent)
            }
        }
    }
}

final class SettingsWindow {
    private var window: NSWindow?
    func show() {
        if window == nil {
            let host = NSHostingView(rootView: SettingsView())
            host.translatesAutoresizingMaskIntoConstraints = false
            let size = host.fittingSize
            let backdrop = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
            backdrop.material = .underWindowBackground
            backdrop.blendingMode = .behindWindow
            backdrop.state = .active
            backdrop.addSubview(host)
            NSLayoutConstraint.activate([
                host.leadingAnchor.constraint(equalTo: backdrop.leadingAnchor),
                host.trailingAnchor.constraint(equalTo: backdrop.trailingAnchor),
                host.topAnchor.constraint(equalTo: backdrop.topAnchor),
                host.bottomAnchor.constraint(equalTo: backdrop.bottomAnchor),
            ])
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "EdgePad"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.isOpaque = false
            w.backgroundColor = .clear
            w.contentView = backdrop
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
