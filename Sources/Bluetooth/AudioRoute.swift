import Foundation
import CoreAudio
import IOBluetooth

/// A2DP can stay active even when the classic Bluetooth API returns false.
/// Only consider the current output when that happens, never an idle headset.
enum AudioRoute {
    static func currentBuds(requireActiveIO: Bool = false) -> IOBluetoothDevice? {
        var property = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var id: AudioDeviceID = 0
        var size = UInt32(MemoryLayout.size(ofValue: id))
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &property,
                                         0, nil, &size, &id) == noErr else { return nil }
        if requireActiveIO {
            property.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
            var running: UInt32 = 0
            size = UInt32(MemoryLayout.size(ofValue: running))
            guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &running) == noErr,
                  running != 0 else { return nil }
        }
        func string(_ selector: AudioObjectPropertySelector) -> String? {
            property.mSelector = selector
            var result: Unmanaged<CFString>?
            size = UInt32(MemoryLayout.size(ofValue: result))
            guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &result) == noErr else { return nil }
            return result?.takeRetainedValue() as String?
        }
        guard let name = string(kAudioObjectPropertyName), BudsModel.detect(from: name)?.isSupported == true,
              let uid = string(kAudioDevicePropertyDeviceUID) else { return nil }
        let address = String(uid.prefix(17)).replacingOccurrences(of: ":", with: "-")
        guard address.range(of: #"^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$"#, options: .regularExpression) != nil,
              let device = IOBluetoothDevice(addressString: address), device.isPaired() else { return nil }
        return device
    }
}
