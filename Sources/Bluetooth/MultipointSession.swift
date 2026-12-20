import Foundation
import Observation
@preconcurrency import IOBluetooth

/// Keep the normal settings channel alive. The second RFCOMM connection is
/// scoped to the same paired Pro device and never opens an audio link itself.
@MainActor @Observable
final class MultipointSession: NSObject, IOBluetoothRFCOMMChannelDelegate {
    enum Phase: String {
        case idle = "Off"
        case waiting = "Needs Seamless connection"
        case opening = "Connecting…"
        case verifying = "Waiting for Buds…"
        case confirmed = "Version confirmed"
        case unconfirmed = "No confirmation"
        case unavailable = "Channel unavailable"
        case rejected = "Version rejected"
    }

    private(set) var enabled = UserDefaults.standard.bool(forKey: "buds4Pro.dualLink")
    private(set) var automatic = UserDefaults.standard.bool(forKey: "buds4Pro.autoAudio")
    private(set) var phase = Phase.idle
    private(set) var report: MultipointReport?
    private(set) var requested = false
    @ObservationIgnored private var observed: Date?
    @ObservationIgnored private var decoder = MultipointProtocol()
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var channel: IOBluetoothRFCOMMChannel?
    @ObservationIgnored private var policy = PlaybackHandoff()
    @ObservationIgnored private var advertised = false
    @ObservationIgnored private var generation = 0

    func preview(_ state: Phase) {
        guard CommandLine.arguments.contains("--preview") else { return }
        enabled = state != .idle
        automatic = enabled
        phase = state
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        UserDefaults.standard.set(value, forKey: "buds4Pro.dualLink")
        if !value { stop(withdraw: true) }
    }

    func setAutomatic(_ value: Bool) {
        automatic = value
        policy = PlaybackHandoff()
        UserDefaults.standard.set(value, forKey: "buds4Pro.autoAudio")
    }

    func stop(withdraw: Bool = false) {
        generation &+= 1
        task?.cancel()
        task = nil
        if withdraw && advertised { _ = send(MultipointProtocol.advertise(false)) }
        advertised = false
        closeChannel()
        phase = .idle
        report = nil
        observed = nil
        policy = PlaybackHandoff()
        requested = false
    }

    private func closeChannel() {
        let previous = channel
        channel = nil
        previous?.close()
        decoder = MultipointProtocol()
    }

    func refresh(using manager: BluetoothManager, device: IOBluetoothDevice?) {
        guard enabled, manager.canControl, manager.connectedModel == .buds4Pro,
              let device, device.isPaired() else { stop(); return }
        guard manager.status.seamlessConnectionEnabled else {
            if phase != .waiting { stop(withdraw: true); phase = .waiting }
            return
        }
        guard phase == .idle || phase == .waiting else { return }
        phase = .opening
        let token = generation
        task = Task { @MainActor [weak self, weak manager] in
            guard let self else { return }
            do {
                try await Task.sleep(for: .seconds(1))
                guard try await self.open(device), self.generation == token else {
                    if self.generation == token { self.failed() }
                    return
                }
                guard manager?.canControl == true, self.send(MultipointProtocol.advertise(true)) else {
                    self.failed()
                    return
                }
                self.advertised = true
                self.phase = .verifying
                var tick = 0
                while self.generation == token, let manager, manager.canControl {
                    if tick == 3 && self.phase == .verifying { self.phase = .unconfirmed }
                    if tick == 0 { manager.requestMultipointReport() }
                    if self.automatic && self.phase == .confirmed {
                        let output = AudioRoute.currentBuds(requireActiveIO: true)
                        let active = device.addressString != nil && output?.addressString == device.addressString
                        let now = Date()
                        if self.policy.shouldRequest(running: active, report: self.report,
                                                    observed: self.observed, now: now) {
                            self.requested = self.send(MultipointProtocol.requestMacAudio)
                            if self.requested { manager.requestMultipointReport() }
                        } else if self.policy.needsReport(at: now) {
                            manager.requestMultipointReport()
                        }
                    }
                    if let time = self.observed, Date().timeIntervalSince(time) > 5 {
                        self.report = nil
                        self.observed = nil
                        self.requested = false
                    }
                    tick += 1
                    try await Task.sleep(for: .seconds(self.automatic || tick <= 5 ? 1 : 3))
                }
            } catch { /* Cancelled on handoff, sleep or disconnect. */ }
        }
    }

    private func open(_ device: IOBluetoothDevice) async throws -> Bool {
        guard var bytes = UUID(uuidString: BudsModel.ServiceUUID.alternative)?.uuid else { return false }
        let uuid = withUnsafeBytes(of: &bytes) { IOBluetoothSDPUUID(bytes: $0.baseAddress!, length: $0.count) }
        for attempt in 0..<3 {
            try Task.checkCancellation()
            var id: BluetoothRFCOMMChannelID = 0
            if let record = device.getServiceRecord(for: uuid),
               record.getRFCOMMChannelID(&id) == kIOReturnSuccess, id > 0 {
                var candidate: IOBluetoothRFCOMMChannel?
                _ = device.openRFCOMMChannelAsync(&candidate, withChannelID: id, delegate: self)
                channel = candidate
                for _ in 0..<25 {
                    try await Task.sleep(for: .milliseconds(100))
                    guard let channel else { break }
                    if channel.isOpen() { return true }
                }
                closeChannel()
            } else if attempt == 0 {
                _ = device.performSDPQuery(nil)
            }
            try await Task.sleep(for: .seconds(1))
        }
        return false
    }

    private func send(_ data: Data) -> Bool {
        guard let channel, channel.isOpen(), data.count <= Int(channel.getMTU()) else { return false }
        var frame = data
        return frame.withUnsafeMutableBytes { bytes in
            channel.writeSync(bytes.baseAddress!.assumingMemoryBound(to: UInt8.self),
                              length: UInt16(bytes.count)) == kIOReturnSuccess
        }
    }

    func update(_ payload: Data) {
        guard advertised, let info = MultipointReport(payload) else { return }
        report = info
        observed = .now
        if !info.background || info.callActive { requested = false }
    }

    private func failed() {
        stop()
        phase = .unavailable
    }

    nonisolated func rfcommChannelData(_ source: IOBluetoothRFCOMMChannel!,
                                      data pointer: UnsafeMutableRawPointer!, length count: Int) {
        guard count > 0, count <= Int(UInt16.max), let pointer else { return }
        let bytes = Data(bytes: pointer, count: count)
        Task { @MainActor in
            guard let source, source === self.channel, self.advertised,
                  let version = self.decoder.receive(bytes) else { return }
            self.phase = (version == 2 || version == 3) ? .confirmed : .rejected
        }
    }

    nonisolated func rfcommChannelClosed(_ source: IOBluetoothRFCOMMChannel!) {
        Task { @MainActor in
            guard let source, self.channel === source else { return }
            self.channel = nil
            if self.advertised { self.failed() }
        }
    }
}
