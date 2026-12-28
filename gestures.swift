// Draw a shape in the middle of the trackpad while holding Command.
import AppKit
import SwiftUI
import Combine

enum Gestures {
    static var enabled: Bool { Settings.d.object(forKey: "gesturesOn") as? Bool ?? true }
    static func action(_ s: Shape) -> GestureAction {
        if let raw = Settings.d.string(forKey: "gesture.\(s.rawValue)"), let a = GestureAction(rawValue: raw) { return a }
        switch s {
        case .tick: return .copyText
        case .circle: return .micMute
        case .zed: return .keepAwake
        case .caret: return .latestDownload
        case .ell: return .workSetup
        }
    }
    // Slot used to store a gesture's recorded keys or chosen Apple Shortcut.
    static func slot(_ s: Shape) -> Int { 100 + Shape.allCases.firstIndex(of: s)! }
}

// MARK: - Stroke tracking (main thread only)
final class Trail: ObservableObject {
    static let shared = Trail()
    @Published var points: [CGPoint] = []
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 310, height: 200),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = NSHostingView(rootView: TrailView())
        return p
    }()
    func show() {
        if let f = NSScreen.main?.visibleFrame { panel.setFrameOrigin(NSPoint(x: f.midX - 155, y: f.midY - 100)) }
        panel.orderFrontRegardless()
    }
    func hide() { panel.orderOut(nil); points = [] }
}

private struct TrailView: View {
    @ObservedObject var trail = Trail.shared
    var body: some View {
        Canvas { context, size in
            var path = Path()
            // Trackpad coordinates have y up; the screen has y down.
            path.addLines(trail.points.map { CGPoint(x: $0.x / 1.55 * size.width, y: (1 - $0.y) * size.height) })
            context.stroke(path, with: .color(.accentColor),
                style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
        }
        .padding(10)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private var stroke: (id: Int32, start: CGPoint, points: [CGPoint], drawing: Bool)?
private var strokeTouch: Int32?
var strokeInProgress: Bool { stroke != nil }
var drawing: Bool { stroke?.drawing == true }

func cancelStroke() {
    if drawing { Trail.shared.hide() }
    stroke = nil
}

func handleStroke(_ sample: (x: Float, y: Float, id: Int32)?, count: Int32) {
    guard keyHeld, count <= 1, Settings.enabled, Gestures.enabled else { cancelStroke(); strokeTouch = sample?.id; return }
    if let f = sample {
        // Width is scaled so distances match the real shape of the trackpad.
        let point = CGPoint(x: Double(f.x) * 1.55, y: Double(f.y))
        if f.id != strokeTouch {
            // Only a finger that lands in the middle while Command is already held can draw.
            let edge = Settings.edgeWidth
            let middle = f.x >= edge && f.x <= 1 - edge && Buttons.index(x: f.x, y: f.y) == nil
                && !Bottom.contains(f.y)
            stroke = middle ? (f.id, point, [point], false) : nil
            if middle { frozenCursor = CGEvent(source: nil)?.location ?? .zero }
        } else if var s = stroke, s.id == f.id {
            s.points.append(point)
            if !s.drawing && hypot(point.x - s.start.x, point.y - s.start.y) > 0.07 {
                s.drawing = true
                Trail.shared.show()
            }
            if s.drawing { Trail.shared.points = s.points }
            stroke = s
        }
        strokeTouch = f.id
    } else {
        strokeTouch = nil
        guard let s = stroke else { return }
        cancelStroke()
        guard s.drawing else { return }
        if let shape = Recognizer.match(s.points) {
            Monitor.shared.log("gesture \(shape.name)")
            let action = Gestures.action(shape)
            if action != .off {
                Haptics.tick()
                action.run(shape)
            }
        } else {
            Monitor.shared.log("gesture not recognised")
        }
    }
}
