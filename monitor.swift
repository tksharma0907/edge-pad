// Live view of what EdgePad detects, plus a small log at ~/Library/Logs/EdgePad.log.
import SwiftUI
import Combine

final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var key = false
    @Published var fingers = 0
    @Published var point: CGPoint?          // 0...1, origin bottom left
    @Published var lines: [String] = []
    @Published var flash: (symbol: String, title: String)?
    private var clearFlash: DispatchWorkItem?

    func show(_ symbol: String, _ title: String) {
        flash = (symbol, title)
        clearFlash?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.flash = nil }
        clearFlash = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }
    private let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/EdgePad.log")
    private let clock: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"; return f
    }()

    private init() { try? Data().write(to: url) }   // start fresh each launch

    func log(_ text: String) {
        let line = "\(clock.string(from: Date()))  \(text)"
        lines = Array((lines + [line]).suffix(5))
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile()
            h.write(Data((line + "\n").utf8))
            try? h.close()
        }
    }

    func setKey(_ held: Bool) {
        if held != key { key = held; log(held ? "⌘ down" : "⌘ up") }
    }

    func touch(_ sample: (x: Float, y: Float, id: Int32)?, count: Int32) {
        if Int(count) != fingers {
            fingers = Int(count)
            if let s = sample { log(String(format: "fingers %d at x %.2f y %.2f, %@", count, s.x, s.y, zoneName(s.x, s.y))) }
            else { log("fingers \(count)") }
        }
        point = sample.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) }
    }

    func zoneName(_ x: Float, _ y: Float) -> String {
        if let i = Buttons.index(x: x, y: y) { return "button \(i + 1)" }
        if x > 1 - Settings.edgeWidth { return "volume edge" }
        if x < Settings.edgeWidth { return "brightness edge" }
        if Bottom.contains(y) { return "bottom edge" }
        return "middle"
    }
}

struct MonitorCard: View {
    @ObservedObject var m = Monitor.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                Label(m.key ? "⌘ held" : "⌘ not held", systemImage: m.key ? "circle.fill" : "circle")
                    .foregroundStyle(m.key ? .green : .secondary)
                Text("Fingers: \(m.fingers)")
                Text(m.point.map { "Zone: \(m.zoneName(Float($0.x), Float($0.y)))" } ?? "Zone: none")
            }
            ForEach(Array(m.lines.enumerated()), id: \.offset) { _, line in
                Text(line).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

// The dot showing where your finger is, drawn over the trackpad picture.
struct FingerDot: View {
    @ObservedObject var m = Monitor.shared
    var body: some View {
        GeometryReader { g in
            if let p = m.point {
                Circle().fill(m.key ? Color.green : Color.white).frame(width: 18, height: 18)
                    .position(x: p.x * g.size.width, y: (1 - p.y) * g.size.height)
            }
        }
        .allowsHitTesting(false)
    }
}
