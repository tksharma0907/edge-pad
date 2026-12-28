// Start at login, using the system's Login Items.
import AppKit
import ServiceManagement
import SwiftUI

enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { Monitor.shared.log("start at login failed: \(error.localizedDescription)") }
    }
    // True when macOS opened the app at login, so the window can stay closed.
    static var launchedAtLogin: Bool {
        NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}

struct LoginToggle: View {
    @State private var on = LoginItem.isOn
    var body: some View {
        Toggle("Start at login", isOn: Binding(get: { on }, set: { LoginItem.set($0); on = LoginItem.isOn }))
            .toggleStyle(.switch)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                on = LoginItem.isOn    // it can also be changed in System Settings
            }
    }
}
