// Bottom edge slider: scrub with the arrow keys, or move through the app switcher.
import AppKit

enum BottomAction: String, CaseIterable, Identifiable {
    case scrub, apps, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .scrub: return "Scrub video or audio (← →)"
        case .apps: return "Switch apps"
        case .off: return "Off"
        }
    }
}

enum Bottom {
    static var action: BottomAction { BottomAction(rawValue: Settings.d.string(forKey: "bottomAction") ?? "") ?? .scrub }
    static var height: Float { Float(Settings.d.object(forKey: "bottomHeight") as? Double ?? 0.12) }
    static func contains(_ y: Float) -> Bool { action != .off && y < height }
}

private var slide: (id: Int32, x: Float, y: Float, moving: Bool)?
private var seenTouch: Int32?
var bottomInProgress: Bool { slide != nil }
var bottomMoving: Bool { slide?.moving == true }

func cancelBottom() { slide = nil }

func handleBottom(_ sample: (x: Float, y: Float, id: Int32)?, count: Int32) {
    guard keyHeld, count <= 1, Settings.enabled else { cancelBottom(); seenTouch = sample?.id; return }
    guard let f = sample else { cancelBottom(); seenTouch = nil; return }
    if f.id != seenTouch {
        // Only a finger that lands here while Command is already held can slide,
        // so a finger resting at the bottom can still Command-click.
        seenTouch = f.id
        let edge = Settings.edgeWidth
        if Bottom.contains(f.y) && f.x >= edge && f.x <= 1 - edge {
            slide = (f.id, f.x, f.y, false)
            frozenCursor = CGEvent(source: nil)?.location ?? .zero
        } else { slide = nil }
        return
    }
    guard var s = slide, s.id == f.id else { return }
    let apps = Bottom.action == .apps
    let step = (apps ? 0.11 : 0.05) / Settings.sensitivity
    if !s.moving {
        // Moving up or across decides between the pointer and the slider.
        if abs(f.y - s.y) > step && abs(f.y - s.y) > abs(f.x - s.x) { slide = nil; return }
        if abs(f.x - s.x) < step { return }
        s.moving = true
        frozenCursor = CGEvent(source: nil)?.location ?? .zero
    }
    while f.x - s.x >= step { pressSlideKey(forward: true, apps: apps); s.x += step }
    while s.x - f.x >= step { pressSlideKey(forward: false, apps: apps); s.x -= step }
    slide = s
}

private func pressSlideKey(forward: Bool, apps: Bool) {
    let code: CGKeyCode = apps ? 48 : (forward ? 124 : 123)          // Tab, Right, Left
    var flags: CGEventFlags = apps ? .maskCommand : [.maskNumericPad, .maskSecondaryFn]
    if apps && !forward { flags.insert(.maskShift) }
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }
    Monitor.shared.log(apps ? "app switcher \(forward ? "next" : "back")" : "scrub \(forward ? "forward" : "back")")
    Haptics.tick()
}
