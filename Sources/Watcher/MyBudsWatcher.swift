import AppKit
import CoreAudio
import Darwin

@MainActor
@main
enum MyBudsWatcher {
    private static let appID = "local.ryanfernandes.budspanel"
    private static var policy = BudsLaunchPolicy()

    static func main() {
        guard let bundle = containingApp() else {
            NSLog("MyBuds watcher: enclosing app bundle could not be located")
            return
        }
        // Read-only smoke test; does not open the app or register a service.
        if CommandLine.arguments.contains("--check") {
            switch available() {
            case true?: print("Buds4 series Bluetooth audio device detected")
            case false?: print("No connected Buds4 series audio device detected")
            case nil: print("Audio device inventory unavailable")
            }
            return
        }
        func sample() {
            let running = !NSRunningApplication.runningApplications(withBundleIdentifier: appID).isEmpty
            guard policy.shouldLaunch(detected: available(), appRunning: running) else { return }
            let token = policy.connection
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.arguments = ["--connection-launch"]
            NSWorkspace.shared.openApplication(at: bundle, configuration: config) { app, error in
                guard error != nil || app == nil else { return }
                NSLog("MyBuds watcher: could not open MyBuds")
                Task { @MainActor in policy.launchFailed(connection: token) }
            }
        }

        sample()
        let timer = Timer(timeInterval: 4, repeats: true) { _ in
            MainActor.assumeIsolated { sample() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.run()
    }

    private static func containingApp() -> URL? {
        // launchd's argv[0] need not be the executable's full path. Ask dyld
        // for the on-disk path, then check the containing signed app identity.
        var capacity: UInt32 = 0
        _ = _NSGetExecutablePath(nil, &capacity)
        guard capacity > 0 else { return nil }
        var path = [CChar](repeating: 0, count: Int(capacity))
        guard path.withUnsafeMutableBufferPointer({ buffer in
            _NSGetExecutablePath(buffer.baseAddress, &capacity)
        }) == 0 else { return nil }
        let url = URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return Bundle(url: url)?.bundleIdentifier == appID ? url : nil
    }

    /// Use only Core Audio's local inventory. Unlike a Bluetooth scan this
    /// needs no new Bluetooth consent, discovery or audio route changes.
    private static func available() -> Bool? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var property = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &size) == noErr else { return nil }
        guard size > 0 else { return false }
        let stride = MemoryLayout<AudioDeviceID>.stride
        guard Int(size).isMultiple(of: stride) else { return nil }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / stride)
        guard ids.withUnsafeMutableBytes({ buffer -> OSStatus in
            guard let data = buffer.baseAddress else { return kAudioHardwareBadPropertySizeError }
            return AudioObjectGetPropertyData(system, &property, 0, nil, &size, data)
        }) == noErr else { return nil }
        return ids.contains { id in
            guard let transport = uint32(id, kAudioDevicePropertyTransportType),
                  transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE,
                  uint32(id, kAudioDevicePropertyDeviceIsAlive) == 1,
                  let name = deviceName(id), BudsModel.detect(from: name)?.isSupported == true else { return false }

            var outputs = address(kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput)
            var outputSize: UInt32 = 0
            return AudioObjectGetPropertyDataSize(id, &outputs, 0, nil, &outputSize) == noErr && outputSize > 0
        }
    }

    private static func deviceName(_ id: AudioDeviceID) -> String? {
        var selector = address(kAudioObjectPropertyName)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(id, &selector, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    private static func uint32(_ id: AudioDeviceID, _ field: AudioObjectPropertySelector) -> UInt32? {
        var selector = address(field)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(id, &selector, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}
