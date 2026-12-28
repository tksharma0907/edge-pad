// Top button row: hold Command and tap (or press) the top of the trackpad.
import SwiftUI

enum ButtonAction: String, CaseIterable, Identifiable {
    case previous, playPause, next, mute, volumeDown, volumeUp, screenshot, keystroke, appleShortcut
    var id: String { rawValue }
    var title: String {
        switch self {
        case .previous: return "Previous"
        case .playPause: return "Play/Pause"
        case .next: return "Next"
        case .mute: return "Mute"
        case .volumeDown: return "Volume down"
        case .volumeUp: return "Volume up"
        case .screenshot: return "Screenshot"
        case .keystroke: return "Keyboard shortcut"
        case .appleShortcut: return "Apple Shortcut"
        }
    }
    var mediaKey: Int {
        switch self {
        case .previous: return 18
        case .playPause: return 16
        case .next: return 17
        case .mute: return 7
        case .volumeDown: return 1
        case .volumeUp: return 0
        case .screenshot, .keystroke, .appleShortcut: return -1    // not media keys
        }
    }
    // `button` picks that button's own recorded keys or shortcut.
    func run(_ button: Int) {
        switch self {
        case .screenshot: Screenshot.take()
        case .keystroke:
            if let combo = KeyCombo.load(button) { combo.send() }
            else { Toast.shared.show("keyboard", "Record keys in Settings") }
        case .appleShortcut:
            let name = AppleShortcuts.name(button)
            if name.isEmpty { Toast.shared.show(symbol, "Choose a shortcut in Settings") }
            else { AppleShortcuts.run(name) }
        default: pressMediaKey(mediaKey)
        }
    }
}

enum Buttons {
    // Fraction of the trackpad, from the top.
    static var height: Float { Float(Settings.d.object(forKey: "rowHeight") as? Double ?? 0.22) }
    // What a button is called: its keys or shortcut name when it has one.
    static func label(_ i: Int) -> String {
        switch action(i) {
        case .keystroke: return KeyCombo.load(i)?.label ?? action(i).title
        case .appleShortcut: return AppleShortcuts.name(i).isEmpty ? action(i).title : AppleShortcuts.name(i)
        default: return action(i).title
        }
    }
    // Relative width of each button: 2 is twice as wide as 1.
    static func weight(_ i: Int) -> Double { Settings.d.object(forKey: "weight\(i)") as? Double ?? 1 }
    static var totalWeight: Double { (0..<count).reduce(0) { $0 + weight($1) } }
    static let defaults: [ButtonAction] = [.previous, .playPause, .next, .mute, .volumeDown, .volumeUp, .playPause, .mute]
    static var enabled: Bool { Settings.d.object(forKey: "buttonsOn") as? Bool ?? true }
    static var count: Int { min(8, max(1, Settings.d.object(forKey: "buttonCount") as? Int ?? 3)) }
    static func action(_ i: Int) -> ButtonAction {
        ButtonAction(rawValue: Settings.d.string(forKey: "button\(i)") ?? "") ?? defaults[i]
    }
    // Which button is under this point, if any. The row spans the full width.
    static func index(x: Float, y: Float) -> Int? {
        guard Settings.enabled, enabled, y > 1 - height else { return nil }
        var end = 0.0
        for i in 0..<count {
            end += weight(i) / totalWeight
            if Double(x) < end { return i }
        }
        return count - 1
    }
}

// MARK: - Tap detection (main thread only)
var pending: (id: Int32, x: Float, y: Float, time: Date, button: Int)?
var swallowClicksUntil = Date.distantPast
var swallowMouseUp = false

func fire(_ button: Int) {
    Monitor.shared.log("button \(button + 1) tapped: \(Buttons.action(button).title)")
    let action = Buttons.action(button)
    action.run(button)
    // Volume and mute already get the macOS popup.
    if action == .playPause {
        // Give the player a moment to react, then report the new state.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            NowPlaying.shared.refresh {
                let playing = NowPlaying.shared.playing
                let symbol = playing == nil ? "playpause.fill" : playing! ? "play.fill" : "pause.fill"
                let title = playing == nil ? "Play/Pause" : playing! ? "Playing" : "Paused"
                Toast.shared.show(symbol, title)
                Monitor.shared.show(symbol, title)
            }
        }
    } else if action == .previous || action == .next {
        Toast.shared.show(action.symbol, action.title)
    } else if (action == .keystroke && KeyCombo.load(button) != nil)
                || (action == .appleShortcut && !AppleShortcuts.name(button).isEmpty) {
        Toast.shared.show(action.symbol, Buttons.label(button))
        Monitor.shared.show(action.symbol, Buttons.label(button))
    }
    Haptics.tick()
}

func handleTap(_ sample: (x: Float, y: Float, id: Int32)?, count: Int32) {
    guard keyHeld, count <= 1 else { pending = nil; lastTouch = sample?.id; return }
    if let f = sample {
        if f.id != lastTouch {
            // A new finger: only a touch that starts on a button counts.
            pending = Buttons.index(x: f.x, y: f.y).map { (f.id, f.x, f.y, Date(), $0) }
            if pending != nil { frozenCursor = CGEvent(source: nil)?.location ?? .zero }
        } else if let p = pending, abs(f.x - p.x) > 0.05 || abs(f.y - p.y) > 0.07 {
            pending = nil   // it moved, so it is not a tap
        }
        lastTouch = f.id
    } else {
        lastTouch = nil
        if let p = pending, Date().timeIntervalSince(p.time) < 0.4 {
            swallowClicksUntil = Date().addingTimeInterval(0.3)   // tap-to-click arrives late
            fire(p.button)
        }
        pending = nil
    }
}
var lastTouch: Int32?

// Returns true when a mouse event belongs to the button row and should be dropped.
func buttonsSwallow(_ type: CGEventType) -> Bool {
    switch type {
    case .leftMouseDown:
        if let p = pending {          // the pad was physically pressed
            fire(p.button)
            pending = nil
            swallowMouseUp = true
            return true
        }
        if Date() < swallowClicksUntil { swallowMouseUp = true; return true }
        return false
    case .leftMouseUp:
        defer { swallowMouseUp = false }
        return swallowMouseUp
    case .mouseMoved, .leftMouseDragged:
        guard pending != nil else { return false }
        CGWarpMouseCursorPosition(frozenCursor)
        return true
    default:
        return false
    }
}

