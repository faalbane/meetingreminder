import CoreAudio

/// Tells whether a call is still going on after its planned end.
@MainActor
protocol Microphone {
    /// Whether any app is listening.
    var isInUse: Bool { get }
}

/// Only asks macOS whether the microphone is running. It hears nothing, so it needs no permission.
struct SystemMicrophone: Microphone {
    var isInUse: Bool {
        AudioObjectID(kAudioObjectSystemObject).values(of: kAudioHardwarePropertyDevices).contains { device in
            // A headset can be one device for both directions. Then music makes it run too, so it does not count.
            device.hasStreams(in: kAudioObjectPropertyScopeInput) && !device.hasStreams(in: kAudioObjectPropertyScopeOutput)
                && device.values(of: kAudioDevicePropertyDeviceIsRunningSomewhere).first == 1
        }
    }
}

/// For the demo.
struct UnusedMicrophone: Microphone {
    let isInUse = false
}

private extension AudioObjectID {
    func hasStreams(in scope: AudioObjectPropertyScope) -> Bool {
        !values(of: kAudioDevicePropertyStreams, in: scope).isEmpty
    }

    /// Empty when macOS does not say.
    func values(of selector: AudioObjectPropertySelector, in scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [UInt32] {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size) == noErr else { return [] }
        var values = [UInt32](repeating: 0, count: Int(size) / MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &values) == noErr else { return [] }
        return values
    }
}
