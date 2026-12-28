// Is media playing or paused? macOS blocks ad-hoc apps from asking MediaRemote
// directly, so the question goes through Apple's own osascript.
import AppKit
import Combine

final class NowPlaying: ObservableObject {
    static let shared = NowPlaying()
    @Published var playing: Bool?          // nil: nothing to play, or unknown
    private var busy = false

    private static let script = """
    ObjC.import('Foundation');
    $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
    const R = $.NSClassFromString('MRNowPlayingRequest');
    R.localNowPlayingItem.isNil() ? 'none' : (R.localIsPlaying ? 'playing' : 'paused');
    """

    // Only asks while the answer is visible: window open or Command held.
    private init() {
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            let windowOpen = NSApp.windows.contains { $0.identifier?.rawValue == "settings" && $0.isVisible && !$0.isMiniaturized }
            if windowOpen || keyHeld { self?.refresh() }
        }
    }

    func refresh(then done: (() -> Void)? = nil) {
        if busy && done == nil { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = ["-l", "JavaScript", "-e", Self.script]
            let pipe = Pipe()
            task.standardOutput = pipe
            var answer = ""
            if (try? task.run()) != nil {
                answer = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            DispatchQueue.main.async {
                self.busy = false
                let state: Bool? = answer == "playing" ? true : answer == "paused" ? false : nil
                if state != self.playing { self.playing = state }
                done?()
            }
        }
    }
}
