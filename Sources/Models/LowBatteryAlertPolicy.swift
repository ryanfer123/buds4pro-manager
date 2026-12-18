/// Evaluates fresh device readings only; absent values cannot arm or rearm an alert.
struct LowBatteryAlertPolicy {
    enum Part: Hashable {
        case left, right, chargingCase
    }

    struct Reading {
        let part: Part
        let percent: Int
        let charging: Bool
    }

    static let lowLevel = 15
    private static let recoveredLevel = 20
    private var alerted: Set<Part> = []

    mutating func evaluate(_ readings: [Reading]) -> [Reading] {
        readings.filter { reading in
            // The protocol currently represents a missing percentage as 0.
            guard (1...100).contains(reading.percent) else { return false }
            if reading.percent >= Self.recoveredLevel { alerted.remove(reading.part) }
            guard !reading.charging, reading.percent <= Self.lowLevel else { return false }
            return alerted.insert(reading.part).inserted
        }
    }
}
