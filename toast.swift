// A small Liquid Glass popup confirming a button tap, top center.
import SwiftUI

// Glass looks flat in a window that is not active, so this panel always draws as active.
private final class GlassPanel: NSPanel {
    @objc func _hasActiveAppearance() -> Bool { true }
}

private struct ToastView: View {
    let symbol: String, title: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold))
            Text(title).font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 20)
        .frame(height: 44)
        .fixedSize()
    }
}

final class Toast {
    static let shared = Toast()
    private let panel = GlassPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    private var hideWork: DispatchWorkItem?

    private init() {
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func show(_ symbol: String, _ title: String) {
        let host = NSHostingView(rootView: ToastView(symbol: symbol, title: title))
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let glass = NSGlassEffectView(frame: host.frame)
        glass.style = .clear
        glass.cornerRadius = size.height / 2
        glass.contentView = host
        panel.contentView = glass
        if let f = NSScreen.main?.visibleFrame {
            panel.setFrame(NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height - 4,
                width: size.width, height: size.height), display: true)
        }
        hideWork?.cancel()
        NSAnimationContext.runAnimationGroup { $0.duration = 0; panel.animator().alphaValue = 1 }
        panel.orderFrontRegardless()
        let work = DispatchWorkItem { [panel] in
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; panel.animator().alphaValue = 0 },
                completionHandler: { if panel.alphaValue == 0 { panel.orderOut(nil) } })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }
}
