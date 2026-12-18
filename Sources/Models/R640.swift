import Foundation

/// SM-R640 status and command layouts. Preserve the other side of a paired
/// setting, and don't infer values for fields omitted by earlier firmware.
struct R640 {
    enum Gesture: Int, CaseIterable, Identifiable {
        case single = 3, double = 2, triple = 1, hold = 0, answer = 4, decline = 5, swipe = 6
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .single: return "Pinch to play or pause"
            case .double: return "Double pinch for next track"
            case .triple: return "Triple pinch for previous track"
            case .hold: return "Pinch and hold"
            case .answer: return "Answer or end calls"
            case .decline: return "Decline calls"
            case .swipe: return "Swipe to adjust volume"
            }
        }
    }

    var quickLaunch: UInt8 = 0
    var gestures: UInt8 = 0
    var adaptiveEQ = false
    var adaptiveVolume = false
    var autoPause = false
    var siren = false
    var voice = false
    var balance = 16
    var beam: UInt8 = 0
    var boost = false
    var reduction = 0
    var loudReduction = false
    var response: UInt8?
    var effects: Pair?
    var spatial: Pair?
    struct Pair: Equatable {
        var first: Bool
        var second: Bool
        init?(_ a: UInt8, _ b: UInt8) {
            guard a <= 1 && b <= 1 else { return nil }
            first = a == 1
            second = b == 1
        }
        var data: Data { Data([first ? 1 : 0, second ? 1 : 0]) }
    }
    var adaptSound = false
    var revision: UInt8 = 0
    var modelID: Int = 0
    var hasStatus: Bool { modelID != 0 }

    init() {}
    init?(_ p: Data) {
        guard p.count >= 54, p[1] == 13 else { return nil }
        let ids = [14,16].map { Int(p[$0]) + 256 * Int(p[$0+1]) }
        guard let color = ids.first(where: { (359...361).contains($0) }) else { return nil }
        modelID = color
        revision = p[0]
        gestures = p[10]
        quickLaunch = p[51]
        balance = min(32, Int(p[25]))
        beam = p[36]
        reduction = min(14, Int(p[37]))
        boost = p[40] == 1
        autoPause = p[46] == 1
        voice = p[47] == 1
        adaptiveEQ = p[49] == 1
        adaptiveVolume = p[50] == 1
        siren = p[52] == 1
        adaptSound = p[53] == 1
        spatial = Pair(p[35], p[42])
        if p.count >= 59 && revision >= 4 { effects = Pair(p[57], p[58]) }
        if p.count >= 62 {
            loudReduction = p[60] == 1
            response = p[61]
        }
    }

    func enabled(_ g: Gesture) -> Bool { gestures & (1 << g.rawValue) != 0 }
    mutating func set(_ g: Gesture, _ enabled: Bool) {
        if enabled { gestures |= 1 << g.rawValue } else { gestures &= ~(1 << g.rawValue) }
    }
    var gesturePayload: Data {
        Data([1] + Gesture.allCases.map { enabled($0) ? UInt8(1) : 0 } + [quickLaunch,1])
    }
    func ambient(_ on: Bool, _ l: Int, _ r: Int) -> Data {
        Data([on ? 1 : 0, UInt8(clamping: min(4,l)), UInt8(clamping: min(4,r)),
              beam, boost ? 1 : 0, UInt8(clamping: min(reduction,14))])
    }
    func monitor(_ on: Bool) -> Data? { response.map { Data([$0, on ? 1 : 0, 0]) } }
}

/// Use the shortest rotation from a reference pose. This is independent of
/// the earbud's axis convention and of the sign of the quaternion.
struct BudPose {
    private let vector: SIMD4<Double>
    init?(_ packet: Data) {
        guard packet.count >= 10, packet.first == 32 else { return nil }
        var v = SIMD4<Double>()
        for i in 0..<4 {
            let j = packet.startIndex + 1 + 2*i
            let bits = UInt16(packet[j]) | (UInt16(packet[j+1]) << 8)
            v[i] = Double(Int16(bitPattern: bits)) / 10000
        }
        let magnitude = (v*v).sum().squareRoot()
        guard (0.85...1.15).contains(magnitude) else { return nil }
        vector = v / magnitude
    }
    func degrees(from start: BudPose) -> Double {
        360 / .pi * acos(min(1, abs((vector * start.vector).sum())))
    }
}
