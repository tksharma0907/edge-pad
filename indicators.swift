// Menu bar icons that show only while the mic is muted or keep awake is on.
import AppKit

final class Indicators: NSObject {
    static let shared = Indicators()
    private var mic: NSStatusItem!
    private var awake: NSStatusItem!

    func start() {
        mic = item("mic.slash.fill", "Mic muted. Click to unmute.", #selector(unmute))
        awake = item("cup.and.saucer.fill", "Keep awake is on. Click to turn off.", #selector(sleepAgain))
        refresh()
        // The mic can also be muted or changed by other apps, so check regularly.
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        mic?.isVisible = Mic.isMuted
        awake?.isVisible = KeepAwake.isOn
    }

    private func item(_ symbol: String, _ help: String, _ action: Selector) -> NSStatusItem {
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: help)?
            .withSymbolConfiguration(.init(pointSize: 15, weight: .regular))
        image?.isTemplate = true     // the menu bar colors it like the system's own icons
        i.button?.image = image
        i.button?.toolTip = help
        i.button?.target = self
        i.button?.action = action
        i.isVisible = false
        return i
    }

    @objc private func unmute() { if Mic.isMuted { Mic.toggle() } }
    @objc private func sleepAgain() { if KeepAwake.isOn { KeepAwake.toggle() } }
}
