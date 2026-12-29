// EdgePad: hold either Command key, then slide a finger along a trackpad edge.
// Right edge = volume, left edge = brightness, bottom edge = scrub or app switcher.
import AppKit
import SwiftUI
import CoreAudio

// MARK: - Settings (edit and rebuild)
let activationKeyCodes: Set<Int64> = [54, 55]   // right and left Command
let activationFlag: CGEventFlags = .maskCommand
// Edge width and sensitivity are set in the app's settings window.

// MARK: - Volume (CoreAudio)
func outputDevice() -> AudioDeviceID {
    var id = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
    return id
}
var volumeAddress = AudioObjectPropertyAddress(
    mSelector: 0x766D7663 /* 'vmvc' virtual main volume */,
    mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
func getVolume() -> Float? {
    var v: Float32 = 0
    var size = UInt32(MemoryLayout<Float32>.size)
    let err = AudioObjectGetPropertyData(outputDevice(), &volumeAddress, 0, nil, &size, &v)
    return err == noErr ? v : nil
}
func setVolume(_ value: Float) {
    var v = Float32(value)
    AudioObjectSetPropertyData(outputDevice(), &volumeAddress, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
}

// MARK: - Brightness (private DisplayServices)
typealias GetBrightnessFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
typealias SetBrightnessFn = @convention(c) (UInt32, Float) -> Int32
let displayServices = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
func builtInDisplay() -> CGDirectDisplayID {
    var ids = [CGDirectDisplayID](repeating: 0, count: 8)
    var n: UInt32 = 0
    CGGetOnlineDisplayList(8, &ids, &n)
    return ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
}
func getBrightness() -> Float? {
    guard let s = dlsym(displayServices, "DisplayServicesGetBrightness") else { return nil }
    var v: Float = 0
    return unsafeBitCast(s, to: GetBrightnessFn.self)(builtInDisplay(), &v) == 0 ? v : nil
}
func setBrightness(_ value: Float) {
    guard let s = dlsym(displayServices, "DisplayServicesSetBrightness") else { return }
    _ = unsafeBitCast(s, to: SetBrightnessFn.self)(builtInDisplay(), value)
}

// MARK: - Gesture state (main thread only)
enum Control { case volume, brightness }
var keyHeld = false
var finger: (x: Float, y: Float, id: Int32)?
var active: (control: Control, anchorY: Float, id: Int32)?
var frozenCursor = CGPoint.zero

// Presses a real media key, so macOS shows its own popup and plays its own sound.
// Key codes: volume up 0, down 1; brightness up 2, down 3.
func pressMediaKey(_ key: Int) {
    Monitor.shared.log("sent media key \(key)")
    let shown = [0: ("speaker.wave.3.fill", "Volume up"), 1: ("speaker.wave.1.fill", "Volume down"),
                 2: ("sun.max.fill", "Brighter"), 3: ("sun.min.fill", "Dimmer"), 7: ("speaker.slash.fill", "Mute"),
                 16: ("playpause.fill", "Play/Pause"), 17: ("forward.fill", "Next"), 18: ("backward.fill", "Previous")][key]
    if let shown { Monitor.shared.show(shown.0, shown.1) }
    for down in [true, false] {
        let state = down ? 0xA : 0xB
        let event = NSEvent.otherEvent(with: .systemDefined, location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)), timestamp: 0,
            windowNumber: 0, context: nil, subtype: 8, data1: (key << 16) | (state << 8), data2: -1)?.cgEvent
        // Drop the held Command key, which would otherwise change what the key does.
        event?.flags = CGEventFlags(rawValue: UInt64(state << 8))
        event?.post(tap: .cghidEventTap)
    }
}

func update() {
    guard Settings.enabled, keyHeld, let f = finger else { active = nil; return }
    if var a = active, a.id == f.id {
        // The Mac has 16 steps; press one key for each step of finger travel.
        let step = 1 / (16 * Settings.sensitivity)
        let up = a.control == .volume ? 0 : 2
        while f.y - a.anchorY >= step { pressMediaKey(up); Haptics.tick(); a.anchorY += step }
        while a.anchorY - f.y >= step { pressMediaKey(up + 1); Haptics.tick(); a.anchorY -= step }
        active = a
        return
    }
    active = nil
    if strokeInProgress || bottomInProgress { return }
    if Buttons.enabled && f.y > 1 - Buttons.height { return }
    let control: Control
    if f.x > 1 - Settings.edgeWidth { control = .volume }
    else if f.x < Settings.edgeWidth { control = .brightness }
    else { return }
    frozenCursor = CGEvent(source: nil)?.location ?? .zero
    active = (control, f.y, f.id)
}

// MARK: - Raw touches (private MultitouchSupport)
typealias ContactCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
typealias CreateListFn = @convention(c) () -> Unmanaged<CFArray>
typealias RegisterFn = @convention(c) (UnsafeMutableRawPointer, ContactCallback) -> Void
typealias StartFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
typealias StopFn = @convention(c) (UnsafeMutableRawPointer) -> Int32

let onContact: ContactCallback = { _, touches, count, _, _ in
    var sample: (x: Float, y: Float, id: Int32)?
    // Only the first record is read, and only when exactly one finger is down.
    // Offsets: identifier 16, state 20, normalized x 32, y 36.
    if count == 1, let t = touches {
        let state = t.load(fromByteOffset: 20, as: Int32.self)
        if state == 3 || state == 4 {
            sample = (t.load(fromByteOffset: 32, as: Float.self),
                      t.load(fromByteOffset: 36, as: Float.self),
                      t.load(fromByteOffset: 16, as: Int32.self))
        }
    }
    DispatchQueue.main.async { finger = sample; Monitor.shared.touch(sample, count: count); handleTap(sample, count: count); handleStroke(sample, count: count); handleBottom(sample, count: count); update() }
    return 0
}

var devices: CFArray?
func startTouches() -> Int {
    guard let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
          let c = dlsym(lib, "MTDeviceCreateList"),
          let r = dlsym(lib, "MTRegisterContactFrameCallback"),
          let s = dlsym(lib, "MTDeviceStart") else { return 0 }
    if let old = devices, let stop = dlsym(lib, "MTDeviceStop"), let remove = dlsym(lib, "MTUnregisterContactFrameCallback") {
        for i in 0..<CFArrayGetCount(old) {
            let d = UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(old, i)!)
            unsafeBitCast(remove, to: RegisterFn.self)(d, onContact)
            _ = unsafeBitCast(stop, to: StopFn.self)(d)
        }
    }
    let list = unsafeBitCast(c, to: CreateListFn.self)().takeRetainedValue()
    devices = list
    for i in 0..<CFArrayGetCount(list) {
        let d = UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, i)!)
        unsafeBitCast(r, to: RegisterFn.self)(d, onContact)
        _ = unsafeBitCast(s, to: StartFn.self)(d, 0)
    }
    return CFArrayGetCount(list)
}

// MARK: - Key and cursor events (needs Accessibility)
var tap: CFMachPort?
let onEvent: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
        keyHeld = false; active = nil; pending = nil; cancelStroke(); cancelBottom()
    } else if type == .flagsChanged {
        if activationKeyCodes.contains(event.getIntegerValueField(.keyboardEventKeycode)) {
            keyHeld = event.flags.contains(activationFlag)
            Monitor.shared.setKey(keyHeld)
            if !keyHeld { cancelStroke(); cancelBottom() }
            update()
        }
    } else if buttonsSwallow(type) {
        return nil
    } else if drawing && (type == .mouseMoved || type == .leftMouseDragged || type == .scrollWheel) {
        if type != .scrollWheel { CGWarpMouseCursorPosition(frozenCursor) }
        return nil
    } else if drawing && type == .leftMouseDown {
        cancelStroke()      // a real click wins over a drawing
    } else if (active != nil || bottomMoving) && (type == .mouseMoved || type == .scrollWheel) {
        // Hold the pointer still while a slider is being dragged.
        if type == .mouseMoved { CGWarpMouseCursorPosition(frozenCursor) }
        return nil
    }
    return Unmanaged.passUnretained(event)
}

func startTap() -> Bool {
    let mask = [CGEventType.flagsChanged, .mouseMoved, .scrollWheel,
                .leftMouseDown, .leftMouseUp, .leftMouseDragged]
        .reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
    guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
        options: .defaultTap, eventsOfInterest: mask, callback: onEvent, userInfo: nil) else { return false }
    tap = t
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
    return true
}

// MARK: - Sleep and wake
// macOS stops delivering touches after sleep, so connect to the trackpad again.
var reconnectWork: DispatchWorkItem?
func reconnectAfterWake() {
    reconnectWork?.cancel()
    let work = DispatchWorkItem {
        keyHeld = false; finger = nil; active = nil; pending = nil; lastTouch = nil
        cancelStroke(); cancelBottom()
        let count = startTouches()
        Haptics.reset()
        if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
        Monitor.shared.log("reconnected after wake, trackpads: \(count)")
    }
    reconnectWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)   // let the hardware come back
}

// MARK: - App
if CommandLine.arguments.contains("--enable-login") {
    LoginItem.set(true)
    print("start at login:", LoginItem.isOn)
    exit(0)
}

if CommandLine.arguments.contains("--selftest") {
    // Reads only; changes nothing.
    print("trackpads:", startTouches())
    print("volume:", getVolume().map { String($0) } ?? "unavailable")
    print("brightness:", getBrightness().map { String($0) } ?? "unavailable")
    print("accessibility:", AXIsProcessTrusted())
    print("haptics:", Haptics.tick())
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var item: NSStatusItem!
    let settings = SettingsWindow()
    @objc func toggleEnabled() { Settings.d.set(!Settings.enabled, forKey: "enabled") }
    func menuNeedsUpdate(_ menu: NSMenu) { menu.items.first?.state = Settings.enabled ? .on : .off }
    @objc func openSettings() { settings.show() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settings.show()
        return true
    }
    func applicationDidFinishLaunching(_ note: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = menuBarIcon()
        let menu = NSMenu()
        menu.addItem(withTitle: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "").target = self
        menu.delegate = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Quit EdgePad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        _ = startTouches()
        Indicators.shared.start()
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in reconnectAfterWake() }
        }
        if !LoginItem.launchedAtLogin { settings.show() }
        let listening = startTap()
        Monitor.shared.log(listening ? "listening for keys" : "no Accessibility permission")
        if !listening {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
            // Retry until the permission is switched on.
            Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { timer in
                if AXIsProcessTrusted() && startTap() { Monitor.shared.log("listening for keys"); timer.invalidate() }
            }
        }
    }
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
