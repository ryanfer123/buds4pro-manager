import Foundation

@Observable
final class BudsStatus: @unchecked Sendable {
    var batteryLeft: Int = 0
    var batteryRight: Int = 0
    private(set) var batteryCase = 0
    private(set) var lastCaseReading: (percent: Int, date: Date?)?
    private(set) var caseCharging = false
    private(set) var isLeftCharging = false
    private(set) var isRightCharging = false
    var settings = Buds4Settings()

    var bothDocked: Bool { placementLeft.isInCase && placementRight.isInCase }
    var docked: Bool { placementLeft.isInCase || placementRight.isInCase }
    var caseLive: Bool { docked && (batteryCase > 0 || caseCharging) }
    var displayedCaseLevel: Int { caseLive ? batteryCase : lastCaseReading?.percent ?? 0 }
    var caseLabel: String {
        if caseCharging { return "Charging" }
        if caseLive { return batteryCase == 100 ? "Full" : "In range" }
        return lastCaseReading == nil ? "No reading" : "Last reported"
    }
    var caseHint: String {
        if caseLive { return caseCharging ? "The case reports external power." : "Case level reported by a docked earbud." }
        let hint = "Put an earbud inside and open the lid to check case charging."
        guard let date = lastCaseReading?.date else { return hint }
        return "Last docked reading at \(date.formatted(date: .omitted, time: .shortened)). " + hint
    }

    /// A worn earbud can repeat the case percentage it saw before removal.
    /// Never advance the timestamp or infer current charging from that copy.
    func updatePower(left: UInt8, right: UInt8, placement: UInt8, caseLevel: UInt8, flags: UInt8,
                     now: Date = Date()) {
        batteryLeft = left <= 100 ? Int(left) : 0
        batteryRight = right <= 100 ? Int(right) : 0
        placementLeft = Placement(rawValue: Int(placement >> 4)) ?? .unknown
        placementRight = Placement(rawValue: Int(placement & 15)) ?? .unknown
        isLeftWearing = placementLeft == .wearing
        isRightWearing = placementRight == .wearing
        isLeftCharging = flags & 16 != 0 && !isLeftWearing
        isRightCharging = flags & 4 != 0 && !isRightWearing
        caseCharging = docked && flags & 1 != 0
        let level = (1...100).contains(caseLevel) ? Int(caseLevel) : 0
        batteryCase = docked ? level : 0
        if level > 0 && (docked || lastCaseReading == nil) {
            lastCaseReading = (level, docked ? now : nil)
        }
    }

    var isLeftWearing: Bool = false
    var isRightWearing: Bool = false

    var placementLeft: Placement = .unknown
    var placementRight: Placement = .unknown

    var isCoupled: Bool = false
    var mainConnection: MainConnection = .right

    var ambientSoundEnabled: Bool = false
    var ambientSoundVolume: Int = 0
    var ambientVoiceFocus: Bool = false

    var noiseControlMode: NoiseControlMode = .off

    // Sound & ANC detail settings (Buds3/4 Pro).
    var ancLevel: Int = 0                    // ANC strength, 0-based step
    var ncWithOneEarbud: Bool = false        // allow noise control with one bud
    var ambientCustomEnabled: Bool = false   // customize ambient per side
    var ambientCustomLeft: Int = 1           // 0...4
    var ambientCustomRight: Int = 1          // 0...4
    var ambientTone: Int = 1                 // 0=low,1=mid,2=high
    var detectConversations: Bool = false
    var detectConversationsDuration: Int = 0 // 0=5s,1=10s,2=15s
    var sidetone: Bool = false               // own voice during calls
    var ambientDuringCalls: Bool = false     // call path control

    // Earbud touch controls (Buds3/4 Pro).
    var touchHoldLeft: TouchHoldAction = .noiseControl
    var touchHoldRight: TouchHoldAction = .noiseControl
    var noiseCycleLeft: NoiseControlCycle = .ancAmbient
    var noiseCycleRight: NoiseControlCycle = .ancAmbient

    // About / Diagnostics.
    var softwareVersion: String = ""
    var serialLeft: String = ""
    var serialRight: String = ""
    var fitLeft: FitResult = .unknown
    var fitRight: FitResult = .unknown

    enum FitResult: Int, Sendable {
        case bad = 0
        case good = 1
        case failed = 2
        case unknown = 99
    }

    // Connection
    /// Samsung Seamless Connection (Bluetooth multipoint between two hosts).
    var seamlessConnectionEnabled: Bool = false

    var equalizerPreset: EqualizerPreset = .off
    /// Per-band gains for the custom 9-band equalizer (Buds4 Pro). Each band is
    /// a signed value in -10...+10. Index 0 = lowest band, 8 = highest.
    var customEqualizerBands: [Int] = Array(repeating: 0, count: 9)
    var customEqualizerEnabled: Bool = false
    /// Per-preset band curves reported by the device via CUSTOM_EQUALIZE_RECV.
    /// Used to visualise each preset's shape on the graph. Index 0 = Normal,
    /// 1 = Bass Boost, … matching EqualizerPreset (excluding .custom). Each
    /// entry is 9 signed gains. Empty until the device responds.
    var presetEqualizerCurves: [[Int]] = []
    var touchpadLocked: Bool = false

    var deviceColor: DeviceColor = .black

    enum Placement: Int, Sendable {
        case unknown = 0
        case wearing = 1
        case notWearing = 2
        case inCase = 3
        case inClosedCase = 4

        /// Open or closed, the bud is on the charging pins either way.
        var isInCase: Bool { self == .inCase || self == .inClosedCase }
    }

    enum MainConnection: Int, Sendable {
        case right = 0
        case left = 1
    }

    enum DeviceColor: Int, Sendable {
        case black = 0
        case white = 1
        case pink = 2
        case blue = 3
        case gold = 4
        case gray = 5
        case green = 6
        case purple = 7
        case violet = 8
        case silver = 9

        var displayName: String {
            switch self {
            case .black: "Black"
            case .white: "White"
            case .pink: "Pink"
            case .blue: "Blue"
            case .gold: "Gold"
            case .gray: "Gray"
            case .green: "Green"
            case .purple: "Purple"
            case .violet: "Violet"
            case .silver: "Silver"
            }
        }
    }
}

extension BudsStatus {
    /// A missing or malformed preset reply is not a flat EQ. Normal is flat
    /// by definition; other built-in curves are shown only when reported.
    var curve: [Int]? {
        if equalizerPreset == .off { return Array(repeating: 0, count: 9) }
        let index = equalizerPreset.rawValue
        let bands = equalizerPreset == .custom ? customEqualizerBands :
            (presetEqualizerCurves.indices.contains(index) ? presetEqualizerCurves[index] : [])
        guard bands.count == 9 else { return nil }
        return bands.map { min(10, max(-10, $0)) }
    }
}

/// Uses a monotonic clock so clock corrections cannot delay automatic refresh.
/// Unsolicited device reports take priority; polling fills in silent periods.
struct BatteryRefreshSchedule {
    static let tick: Duration = .seconds(15)
    private var lastRequest: ContinuousClock.Instant?
    private var lastStatus: ContinuousClock.Instant?

    mutating func recordRequest(at now: ContinuousClock.Instant) { lastRequest = now }
    mutating func recordStatus(at now: ContinuousClock.Instant) { lastStatus = now }

    func shouldPoll(at now: ContinuousClock.Instant, docked: Bool) -> Bool {
        let interval: Duration = docked || lastStatus == nil ? Self.tick : .seconds(45)
        if let lastRequest, now - lastRequest < interval { return false }
        if let lastStatus, now - lastStatus < interval { return false }
        return true
    }
}
