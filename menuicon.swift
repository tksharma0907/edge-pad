// Menu bar icon: a trackpad with the button row on top and a slider at each side.
import AppKit

func menuBarIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
        NSColor.black.set()
        let pad = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 18, height: 13), xRadius: 3.5, yRadius: 3.5)
        pad.lineWidth = 1.3
        pad.stroke()
        for x in [4.0, 8.75, 13.5] {      // three top buttons
            NSBezierPath(roundedRect: NSRect(x: x, y: 10.2, width: 2.5, height: 2), xRadius: 1, yRadius: 1).fill()
        }
        for (x, knob) in [(5.0, 4.2), (15.0, 6.4)] {   // edge sliders
            NSBezierPath(roundedRect: NSRect(x: x - 0.5, y: 3.6, width: 1, height: 5), xRadius: 0.5, yRadius: 0.5).fill()
            NSBezierPath(ovalIn: NSRect(x: x - 1.5, y: knob, width: 3, height: 3)).fill()
        }
        return true
    }
    image.isTemplate = true      // follows the light or dark menu bar
    image.accessibilityDescription = "EdgePad"
    return image
}
