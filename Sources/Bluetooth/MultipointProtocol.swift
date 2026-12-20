import Foundation

/// The normal control channel reports device state. The separate SMEP service
/// negotiates the Mac's transient Auto Switch version. No account fields.
struct MultipointReport: Equatable {
    let supported: Bool
    let state: UInt8
    let background: Bool
    let streams: UInt8
    var callActive: Bool { streams & 0x12 != 0 }

    init?(_ payload: Data) {
        let b = Array(payload.prefix(5))
        guard b.count == 5, b[1] <= 1, b[2] <= 1, b[3] <= 1 else { return nil }
        supported = b[1] == 1
        state = b[2]
        background = b[3] == 1
        streams = b[4]
    }
}

struct MultipointProtocol {
    static func advertise(_ enabled: Bool) -> Data {
        SppMessage(messageId: .smep, payload: Data([0x43, 4, 3, 4, 0, 0, 11, enabled ? 2 : 0]))
            .encode(legacy: false)
    }

    static let requestMacAudio = SppMessage(messageId: .smep, payload: Data([0x71, 1]),
                                            isResponse: true).encode(legacy: false)

    private var buffer = Data()

    /// Notifications can be split across callbacks or coalesced. Only accept
    /// an intact property notification for the version we advertised.
    mutating func receive(_ bytes: Data) -> UInt8? {
        buffer.append(bytes)
        var latest: UInt8?
        while let marker = buffer.firstIndex(of: 0xFC) {
            buffer.removeFirst(marker - buffer.startIndex)
            let start = buffer.startIndex
            guard buffer.count >= 4 else { return latest }
            let size = Int(buffer[start+1]) + Int(buffer[start+2] & 3) * 256
            guard size >= 3, buffer[start+3] == MessageId.smep.rawValue else {
                buffer.removeFirst()
                continue
            }
            guard buffer.count >= size + 4 else { return latest }
            guard let message = SppMessage.decode(buffer.prefix(size+4)) else {
                buffer.removeFirst()
                continue
            }
            buffer.removeFirst(size + 4)
            let payload = message.payload
            if !message.isFragment, payload.count >= 11,
               payload.starts(with: [0x45, 2, 5, 0x4C, 11]) {
                latest = payload[7]
            }
        }
        buffer.removeAll(keepingCapacity: true)
        return latest
    }
}

/// Arm once per new playback interval. Never compete with a call or reacquire
/// focus repeatedly while the same Mac stream is still running.
struct PlaybackHandoff {
    private var started: Date?
    private var attempted = false
    private var lastRequest: Date?

    func needsReport(at now: Date) -> Bool {
        guard let started else { return false }
        return !attempted && now.timeIntervalSince(started) <= 4
    }

    mutating func shouldRequest(running: Bool, report: MultipointReport?, observed: Date?, now: Date) -> Bool {
        guard running else {
            started = nil
            attempted = false
            return false
        }
        if started == nil { started = now }
        guard let started, !attempted, let report, let observed, observed >= started,
              now.timeIntervalSince(observed) >= 0, now.timeIntervalSince(observed) <= 2 else { return false }
        guard report.supported, report.background, !report.callActive, report.streams & 0xE8 == 0 else {
            attempted = true
            return false
        }
        guard now.timeIntervalSince(started) >= 1 else { return false }
        attempted = true
        guard now.timeIntervalSince(started) <= 4,
              lastRequest.map({ now.timeIntervalSince($0) >= 8 }) ?? true else { return false }
        lastRequest = now
        return true
    }
}
