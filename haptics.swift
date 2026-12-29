// Trackpad ticks through the private MultitouchSupport actuator.
// NSHapticFeedbackManager is unreliable for an app that is in the background.
import Foundation

enum Haptics {
    private typealias DeviceIDFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
    private typealias CreateFn = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias OpenFn = @convention(c) (CFTypeRef) -> Int32
    private typealias ActuateFn = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32

    private static let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private static func fn<T>(_ name: String, _ type: T.Type) -> T? {
        dlsym(lib, name).map { unsafeBitCast($0, to: T.self) }
    }

    // Actuators of the trackpads found by startTouches(), opened once.
    private static var cache: [CFTypeRef]?
    static func reset() { cache = nil }
    private static var actuators: [CFTypeRef] {
        if let cache { return cache }
        let found = openActuators()
        cache = found
        return found
    }
    private static func openActuators() -> [CFTypeRef] {
        guard let list = devices, let deviceID = fn("MTDeviceGetDeviceID", DeviceIDFn.self),
              let create = fn("MTActuatorCreateFromDeviceID", CreateFn.self),
              let open = fn("MTActuatorOpen", OpenFn.self) else { return [] }
        return (0..<CFArrayGetCount(list)).compactMap { i in
            var id: UInt64 = 0
            let device = UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, i)!)
            guard deviceID(device, &id) == 0, let a = create(id)?.takeRetainedValue(), open(a) == 0 else { return nil }
            return a
        }
    }

    static var enabled: Bool { Settings.d.object(forKey: "haptics") as? Bool ?? true }
    static var strength: Int32 { Int32(Settings.d.object(forKey: "hapticStrength") as? Int ?? 4) }

    @discardableResult
    static func tick() -> Bool {
        guard enabled, let actuate = fn("MTActuatorActuate", ActuateFn.self) else { return false }
        var ok = false
        for a in actuators where actuate(a, strength, 0, 0, 0) == 0 { ok = true }
        return ok
    }
}
