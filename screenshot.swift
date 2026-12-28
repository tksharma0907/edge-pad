// Select an area: saved to the Desktop and copied to the clipboard.
import AppKit

enum Screenshot {
    private static var running = false

    static func take() {
        guard !running else { return }
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()    // shows the system prompt the first time
            Toast.shared.show("exclamationmark.triangle.fill", "Allow Screen Recording for EdgePad")
            return
        }
        running = true
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop/Screenshot \(stamp.string(from: Date())).png")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-i", url.path]     // -i: drag to select, Space for a window, Esc cancels
        task.terminationHandler = { _ in
            DispatchQueue.main.async {
                running = false
                guard let png = try? Data(contentsOf: url) else { return }   // cancelled
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setData(png, forType: .png)
                Monitor.shared.log("screenshot saved and copied")
                Toast.shared.show("doc.on.clipboard.fill", "Screenshot copied")
            }
        }
        // Wait a moment so the tap's own click does not land on the crosshair.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            do { try task.run() } catch { running = false }
        }
    }
}
